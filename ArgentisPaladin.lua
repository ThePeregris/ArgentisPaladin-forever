-- [[ Argentis |cffF58CBAPaladin|r ]]
-- Author:  ThePeregris
-- Version: 2.1-forever (port do 2.0 para o cliente do WoW Forever)
-- Target:  WoW Forever (UI da familia Mainline, Lua 5.1, Interface 16001)
-- Requires: ArgentisCore 1.13-forever+
--
-- Correcoes aplicadas nesta revisao:
--   * PLAIN agora inclui nomod:ctrl ("nomod:alt,nomod:shift,nomod:ctrl") para que segurar Ctrl
--     reserve a tecla exclusivamente para Holy Strike (Ret) e Consecration (Prot).
--   * Guardas defensivas para Argentis.Core e Argentis.UI (evita abortar se o Core falhar).
--   * Known() protege Core.FindSpellId com pcall.
--   * Paladin.RebuildMacros() executa cada builder com pcall e exibe erro no chat se falhar.

Argentis = Argentis or {}
Argentis.Paladin = Argentis.Paladin or {}

local Paladin = Argentis.Paladin
local Core = Argentis.Core
local UI = Argentis.UI

local MACRO_LIMIT = 1000 -- margem de seguranca para o atributo macrotext

-- ==========================================
-- [0] DADOS: SEALS / BLESSINGS / AURAS
-- ==========================================
local OpenerOptions = { "Seal of the Crusader", "Seal of Wisdom", "Seal of Light", "None" }
local MainOptions = { "Seal of Command", "Seal of Righteousness", "Seal of Wisdom" }

local BlessingOptions = {
    "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings",
    "Blessing of Sanctuary", "Blessing of Light", "Blessing of Salvation"
}

local GreaterBlessings = {
    ["Blessing of Might"]     = "Greater Blessing of Might",
    ["Blessing of Wisdom"]    = "Greater Blessing of Wisdom",
    ["Blessing of Kings"]     = "Greater Blessing of Kings",
    ["Blessing of Sanctuary"] = "Greater Blessing of Sanctuary",
    ["Blessing of Light"]     = "Greater Blessing of Light",
    ["Blessing of Salvation"] = "Greater Blessing of Salvation"
}

local AuraOptions = {
    "Sanctity Aura", "Devotion Aura", "Retribution Aura", "Concentration Aura",
    "Fire Resistance Aura", "Frost Resistance Aura", "Shadow Resistance Aura"
}
local AuraFallback = { "Devotion Aura", "Retribution Aura", "Concentration Aura" }

local DEFAULTS = {
    Enabled = true,
    Opener = "Seal of the Crusader",
    Main = "Seal of Command",
    Blessing = "Blessing of Might",
    Aura = "Sanctity Aura",
    Aura2 = "Devotion Aura",
    Ret = { Enabled = true },
    Prot = { Enabled = true },
    Holy = { Enabled = true },
}

local function DB()
    return ArgentisPalDB
end

-- ==========================================
-- [1] GERADOR DE MACROS
-- ==========================================
-- Somente feiticos CONHECIDOS entram na macro. 'Seen' guarda o resultado de cada nome
-- consultado, para o diagnostico /agpal check.
local Seen = {}

local function Known(spellName)
    if not spellName or not (Core and Core.FindSpellId) then
        if spellName then Seen[spellName] = false end
        return false
    end
    local ok, id = pcall(Core.FindSpellId, spellName)
    local found = ok and id ~= nil
    Seen[spellName] = found
    return found
end

-- alts = { {condicoes, feitico}, ... }  ->  "/cast [c1] A; [c2] B"
-- 'condicoes' pode ser uma TABELA de grupos: {g1, g2} -> "[g1][g2] A" (OR de grupos, sintaxe nativa)
local function CastAlt(lines, alts)
    local parts = {}
    for i = 1, #alts do
        local cond, spell = alts[i][1], alts[i][2]
        if spell and Known(spell) then
            if type(cond) == "table" then
                local groups = {}
                for g = 1, #cond do groups[#groups + 1] = "[" .. cond[g] .. "]" end
                parts[#parts + 1] = table.concat(groups) .. " " .. spell
            elseif cond and cond ~= "" then
                parts[#parts + 1] = "[" .. cond .. "] " .. spell
            else
                parts[#parts + 1] = spell
            end
        end
    end
    if #parts > 0 then
        lines[#lines + 1] = "/cast " .. table.concat(parts, "; ")
    end
end

local function Cast(lines, cond, spell)
    CastAlt(lines, { { cond, spell } })
end

-- Condicoes das linhas de rotacao: ALT reserva a tecla para o Smart Buff,
-- SHIFT para seals/curas e CTRL para Holy Strike (Ret) / Consecration (Prot).
local PLAIN = "nomod:alt,nomod:shift,nomod:ctrl"

-- ALT = Smart Buff (mouseover amigo > voce). CTRL+ALT = Greater Blessing.
local function AddSmartBuff(lines, db)
    local blessing = db.Blessing
    local greater = GreaterBlessings[blessing]
    local alts = {}
    if greater then
        alts[#alts + 1] = { { "mod:alt,mod:ctrl,@mouseover,help,nodead", "mod:alt,mod:ctrl,@player" }, greater }
    end
    alts[#alts + 1] = { { "mod:alt,@mouseover,help,nodead", "mod:alt,@player" }, blessing }
    CastAlt(lines, alts)
end

-- Cura/acao em alvo amigo: mouseover > alvo atual > voce (a mesma ordem do 2.0).
local function HealAlts(cond, spell)
    return {
        { { cond .. ",@mouseover,help,nodead", cond .. ",help,nodead", cond .. ",@player" }, spell },
    }
end

local function AddAlts(lines, alts)
    CastAlt(lines, alts)
end

-- Usa a aura configurada; se ela nao existir (ex.: Sanctity Aura exige talento), cai numa aura basica.
local function ResolveAura(name)
    if name and Known(name) then return name end
    for i = 1, #AuraFallback do
        if Known(AuraFallback[i]) then return AuraFallback[i] end
    end
    return nil
end

local Builders = {}

-- Shortcut 1 - Retribution
-- Shift = Seal principal | Shift+Ctrl = Seal de abertura | Ctrl = Holy Strike | Alt = Smart Buff
function Builders.Ret()
    local db = DB()
    local lines = { "#showtooltip", "/startattack [nomod:alt,harm,nodead]" }
    AddSmartBuff(lines, db)
    local opener = nil
    if db.Opener and db.Opener ~= "None" then opener = db.Opener end
    CastAlt(lines, {
        { "mod:shift,mod:ctrl,nomod:alt", opener },
        { "mod:shift,nomod:alt", db.Main },
    })
    Cast(lines, PLAIN, "Hammer of Wrath")
    Cast(lines, PLAIN, "Crusader Strike")
    Cast(lines, PLAIN, "Exorcism")
    Cast(lines, PLAIN, "Judgement")
    Cast(lines, "mod:ctrl,nomod:alt,nomod:shift", "Holy Strike")
    return table.concat(lines, "\n")
end

-- Shortcut 2 - Protection
-- Shift = Seal of Righteousness | Shift+Ctrl = Seal of Wisdom | Ctrl = Consecration | Alt = Smart Buff
function Builders.Prot()
    local db = DB()
    local lines = { "#showtooltip", "/startattack [nomod:alt,harm,nodead]" }
    AddSmartBuff(lines, db)
    CastAlt(lines, {
        { "mod:shift,mod:ctrl,nomod:alt", "Seal of Wisdom" },
        { "mod:shift,nomod:alt", "Seal of Righteousness" },
    })
    Cast(lines, PLAIN, "Holy Shield")
    Cast(lines, PLAIN, "Crusader Strike")
    Cast(lines, PLAIN, "Judgement")
    Cast(lines, "mod:ctrl,nomod:alt,nomod:shift", "Consecration")
    return table.concat(lines, "\n")
end

-- Shortcut 3 - Holy (nao ataca)
-- (nenhum) = Holy Light | Shift = Flash of Light | Ctrl = Cleanse | Shift+Ctrl = Lay on Hands | Alt = Smart Buff
function Builders.Holy()
    local db = DB()
    local lines = { "#showtooltip" }
    AddSmartBuff(lines, db)
    AddAlts(lines, HealAlts("nomod:alt,nomod:shift,nomod:ctrl", "Holy Light"))
    AddAlts(lines, HealAlts("nomod:alt,mod:shift,nomod:ctrl", "Flash of Light"))
    AddAlts(lines, HealAlts("nomod:alt,nomod:shift,mod:ctrl", "Cleanse"))
    AddAlts(lines, HealAlts("nomod:alt,mod:shift,mod:ctrl", "Lay on Hands"))
    return table.concat(lines, "\n")
end

-- Utilidades (substitui a checagem de aura/Righteous Fury ativos do 2.0):
-- (nenhum) = Aura | Ctrl = Aura 2 | Shift = Righteous Fury | Alt = Smart Buff
function Builders.Util()
    local db = DB()
    local lines = { "#showtooltip" }
    AddSmartBuff(lines, db)
    CastAlt(lines, {
        { "mod:shift,nomod:alt", "Righteous Fury" },
        { "mod:ctrl,nomod:shift,nomod:alt", ResolveAura(db.Aura2) },
        { "nomod:alt,nomod:shift,nomod:ctrl", ResolveAura(db.Aura) },
    })
    return table.concat(lines, "\n")
end

-- ==========================================
-- [2] BOTÕES SEGUROS
-- ==========================================
local ButtonNames = {
    Ret  = "ArgentisPaladinRet",
    Prot = "ArgentisPaladinProt",
    Holy = "ArgentisPaladinHoly",
    Util = "ArgentisPaladinUtil",
}

local Buttons = {}
local pendingRebuild = false

local function EnsureButton(key)
    if Buttons[key] then return Buttons[key] end
    local btn = CreateFrame("Button", ButtonNames[key], UIParent, "SecureActionButtonTemplate")
    btn:SetSize(1, 1)
    btn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
    btn:RegisterForClicks("AnyUp") -- /click usa o clique "up" por padrão
    btn:SetAttribute("type", "macro")
    Buttons[key] = btn
    return btn
end

local function ModuleEnabled(key)
    local db = DB()
    if not db or not db.Enabled then return false end
    if key == "Util" then return true end
    return db[key] and db[key].Enabled
end

Paladin.MacroText = {}

-- Atributos de botoes seguros so podem ser alterados FORA de combate.
function Paladin.RebuildMacros()
    if not DB() then return end
    if InCombatLockdown() then
        pendingRebuild = true
        return
    end
    pendingRebuild = false
    Seen = {}
    for key, builder in pairs(Builders) do
        local ok, text = pcall(builder)
        if not ok or type(text) ~= "string" then
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Erro ao gerar macro " .. key .. ": " .. tostring(text))
            text = ""
        elseif #text > MACRO_LIMIT then
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Macro " .. key ..
                " ficou grande demais (" .. #text .. " caracteres).")
        end
        Paladin.MacroText[key] = text
        local btn = EnsureButton(key)
        if ModuleEnabled(key) then
            btn:SetAttribute("macrotext", text)
        else
            btn:SetAttribute("macrotext", "")
        end
    end
end

-- ==========================================
-- [3] SLASH COMMANDS
-- ==========================================
local function PrintClickHelp(key)
    DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Crie uma macro com: |cffffffff/click " .. ButtonNames[key] .. "|r")
end

-- /agpal1..3 foram descontinuados: um slash command de addon nao pode lancar feiticos no Forever.
SLASH_AGPALR1 = "/agpal1"; SlashCmdList["AGPALR"] = function() PrintClickHelp("Ret") end
SLASH_AGPALP1 = "/agpal2"; SlashCmdList["AGPALP"] = function() PrintClickHelp("Prot") end
SLASH_AGPALH1 = "/agpal3"; SlashCmdList["AGPALH"] = function() PrintClickHelp("Holy") end

-- /agpal [ret|prot|holy|util] imprime a macro gerada; /agpal check lista feiticos NAO encontrados.
SLASH_AGPAL1 = "/agpal"
SlashCmdList["AGPAL"] = function(msg)
    msg = string.lower(msg or "")
    local map = { ret = "Ret", prot = "Prot", holy = "Holy", util = "Util" }

    if msg == "check" then
        Paladin.RebuildMacros()
        local missing = {}
        for name, ok in pairs(Seen) do
            if not ok then missing[#missing + 1] = name end
        end
        table.sort(missing)
        if #missing == 0 then
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Todos os feitiços das macros foram encontrados.")
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Não encontrados (ainda não aprendidos ou com outro nome):")
            for i = 1, #missing do
                DEFAULT_CHAT_FRAME:AddMessage("  " .. missing[i])
            end
        end
        return
    end

    local key = map[msg]
    if not key then
        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Uso: /agpal ret | prot | holy | util | check")
        return
    end
    Paladin.RebuildMacros()
    PrintClickHelp(key)
    for line in string.gmatch((Paladin.MacroText[key] or "") .. "\n", "([^\n]*)\n") do
        DEFAULT_CHAT_FRAME:AddMessage("  " .. line)
    end
end

-- ==========================================
-- [4] PAINEL DE CONFIGURAÇÃO ("/ag paladin")
-- ==========================================
local function MacroPreview(content, key, y)
    local box = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box:SetPoint("TOPLEFT", content, "TOPLEFT", 4, y)
    box:SetWidth(380)
    box:SetJustifyH("LEFT")
    box:SetText("|cffffcc00Macro gerada|r  (|cffffffff/click " .. ButtonNames[key] .. "|r)\n|cffffffff/agpal " ..
        string.lower(key) .. "|r imprime o texto no chat.")
    return box
end

local function BuildGeneralTab(content, db)
    if not (UI and UI.CreateToggle and UI.CreateCycleButton) then return end

    UI.CreateToggle(content, "ArgentisPaladin_EnabledCheck", "Módulo Ativo", 4, -4,
        function() return db.Enabled end,
        function(v) db.Enabled = v; Paladin.RebuildMacros() end)

    UI.CreateCycleButton(content, "ArgentisPaladin_BlessingCycle", "Blessing (ALT)", 4, -30,
        BlessingOptions,
        function() return db.Blessing end,
        function(v) db.Blessing = v; Paladin.RebuildMacros() end)

    UI.CreateCycleButton(content, "ArgentisPaladin_AuraCycle", "Aura (Util)", 4, -56,
        AuraOptions,
        function() return db.Aura end,
        function(v) db.Aura = v; Paladin.RebuildMacros() end)

    UI.CreateCycleButton(content, "ArgentisPaladin_Aura2Cycle", "Aura 2 (Util + CTRL)", 4, -82,
        AuraOptions,
        function() return db.Aura2 end,
        function(v) db.Aura2 = v; Paladin.RebuildMacros() end)

    local info = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -114)
    info:SetWidth(380)
    info:SetJustifyH("LEFT")
    info:SetText(
        "|cffffcc00Como usar|r\nCrie uma macro por atalho e coloque-a na barra:\n" ..
        "|cffffffff/click ArgentisPaladinRet|r  (Shortcut 1)\n" ..
        "|cffffffff/click ArgentisPaladinProt|r  (Shortcut 2)\n" ..
        "|cffffffff/click ArgentisPaladinHoly|r  (Shortcut 3)\n" ..
        "|cffffffff/click ArgentisPaladinUtil|r  (Aura / Righteous Fury)\n\n" ..
        "ALT = Smart Buff (mouseover > você). CTRL+ALT = Greater Blessing.\n" ..
        "|cffffffff/agpal check|r lista feitiços não encontrados."
    )
end

local function BuildShortcut1Tab(content, db)
    if not (UI and UI.CreateToggle and UI.CreateCycleButton) then return end

    UI.CreateToggle(content, "ArgentisPaladin_RetEnabledCheck", "Ativo", 4, -4,
        function() return db.Ret.Enabled end,
        function(v) db.Ret.Enabled = v; Paladin.RebuildMacros() end)

    UI.CreateCycleButton(content, "ArgentisPaladin_OpenerCycle", "Seal de Abertura (SHIFT+CTRL)", 4, -34,
        OpenerOptions,
        function() return db.Opener end,
        function(v) db.Opener = v; Paladin.RebuildMacros() end)

    UI.CreateCycleButton(content, "ArgentisPaladin_MainCycle", "Seal Principal (SHIFT)", 4, -60,
        MainOptions,
        function() return db.Main end,
        function(v) db.Main = v; Paladin.RebuildMacros() end)

    MacroPreview(content, "Ret", -92)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -134)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Prioridade (Ret)|r\n" ..
        "Hammer of Wrath > Crusader Strike > Exorcism > Judgement.\n" ..
        "SHIFT = Seal principal | SHIFT+CTRL = Seal de abertura | CTRL = Holy Strike.\n\n" ..
        "Sem leitura de buff/mana, o Seal e o Holy Strike passam a ser manuais; " ..
        "Judgement só sai com Seal ativo, e Hammer of Wrath/Exorcism só quando usáveis."
    )
end

local function BuildShortcut2Tab(content, db)
    if not (UI and UI.CreateToggle) then return end

    UI.CreateToggle(content, "ArgentisPaladin_ProtEnabledCheck", "Ativo", 4, -4,
        function() return db.Prot.Enabled end,
        function(v) db.Prot.Enabled = v; Paladin.RebuildMacros() end)

    MacroPreview(content, "Prot", -34)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -80)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Prioridade (Prot)|r\n" ..
        "Holy Shield > Crusader Strike > Judgement.\n" ..
        "SHIFT = Seal of Righteousness | SHIFT+CTRL = Seal of Wisdom | CTRL = Consecration.\n" ..
        "Righteous Fury fica na macro Util (SHIFT).\n\n" ..
        "O limite de Mana% da Consecration não existe mais: uma macro não lê a mana, " ..
        "então ela é usada por CTRL."
    )
end

local function BuildShortcut3Tab(content, db)
    if not (UI and UI.CreateToggle) then return end

    UI.CreateToggle(content, "ArgentisPaladin_HolyEnabledCheck", "Ativo", 4, -4,
        function() return db.Holy.Enabled end,
        function(v) db.Holy.Enabled = v; Paladin.RebuildMacros() end)

    MacroPreview(content, "Holy", -34)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -80)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Cura (Holy)|r  alvo: mouseover > alvo atual > você\n" ..
        "(nenhum) = Holy Light | SHIFT = Flash of Light | CTRL = Cleanse | " ..
        "SHIFT+CTRL = Lay on Hands | ALT = Smart Buff.\n\n" ..
        "Os limites de HP% (Lay on Hands / Holy Light / Flash) e a escolha automática do " ..
        "Cleanse por tipo de debuff não existem mais: uma macro não lê a vida nem os debuffs. " ..
        "Você escolhe a cura pelo modificador. Não ataca automaticamente."
    )
end

local paladinPanel = nil
local function TogglePaladinPanel()
    if not (UI and UI.CreatePanel and UI.TogglePanel) then
        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r ArgentisCore UI não disponível.")
        return
    end
    if not paladinPanel then
        paladinPanel = UI.CreatePanel("Argentis Paladin", ArgentisPalDB, {
            { title = "Geral",      build = BuildGeneralTab },
            { title = "Shortcut 1", build = BuildShortcut1Tab },
            { title = "Shortcut 2", build = BuildShortcut2Tab },
            { title = "Shortcut 3", build = BuildShortcut3Tab }
        })
    end
    UI.TogglePanel(paladinPanel)
end

-- ==========================================
-- [5] INIT
-- ==========================================
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
loadFrame:RegisterEvent("SPELLS_CHANGED")
loadFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

loadFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        Core = Argentis.Core
        UI = Argentis.UI
        if not (Core and Core.ApplyDefaults) then
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Erro: ArgentisCore não foi carregado corretamente.")
            return
        end

        ArgentisPalDB = ArgentisPalDB or {}
        Core.ApplyDefaults(ArgentisPalDB, DEFAULTS)

        if Core.RegisterPanelCommand then
            Core.RegisterPanelCommand("paladin", TogglePaladinPanel)
        end
        if Core.RegisterModuleCommand then
            Core.RegisterModuleCommand("ArgentisPaladin", "/ag paladin")
        end

        local _, class = UnitClass("player")
        if class ~= "PALADIN" then
            DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Este personagem não é Paladin; os botões não foram criados.")
            return
        end

        Paladin.RebuildMacros()
        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r v2.1-forever Loaded.")
        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Configuração: |cffffffff/ag paladin|r  Uso: |cffffffff/click ArgentisPaladinRet|r")

    elseif not DB() then
        return

    elseif event == "SPELLS_CHANGED" then
        local _, class = UnitClass("player")
        if class == "PALADIN" then Paladin.RebuildMacros() end

    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingRebuild then Paladin.RebuildMacros() end
    end
end)
