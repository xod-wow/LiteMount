--[[----------------------------------------------------------------------------

  LiteMount/UI/Ruledit.lua

  Pop-over to edit a user rule.

  Copyright 2011 Mike Battersby

----------------------------------------------------------------------------]]--

local _, LM = ...

local L = LM.L

--[[------------------------------------------------------------------------]]--

-- Maximum height of dropdown menus before they scroll, 1/3 of screen. This
-- might be too small for 1080p screens, not sure.

local function GetScrollExtent()
    local _, y = GetPhysicalScreenSize()
    return math.floor(y/3)
end

--[[------------------------------------------------------------------------]]--


local function SetArgFromPickerFunction(owner)
    LiteMountPicker:SetCallback(
        function (m)
            owner:SetArg(m.name)
        end)
    LiteMountRulesPanel:PopOver(LiteMountPicker)
end

local function ArgsGenerate(dropdown, rootDescription, data)
    if not data then return end

    local parent = dropdown:GetParent()

    rootDescription:SetScrollMode(GetScrollExtent())

    for _,item in ipairs(data) do
        if item.val == 'PICKER' then
            rootDescription:CreateButton(item.text, function () SetArgFromPickerFunction(parent) end)
        else
            local menuItem
            if item.val or #item == 0 then
                -- We are using Checkbox here to make it obvious in the UI that you
                -- can also select the submenus, not just the leaf items. Calling
                -- CloseMenu here is evil but returning MenuResponse.CloseAll doesn't
                -- work properly with nested menus.
                local IsChecked = function () return parent.arg == item.val end
                local Set = function () parent:SetArg(item.val) dropdown:CloseMenu() end
                menuItem = rootDescription:CreateCheckbox(item.text, IsChecked, Set)
                if type(item.tooltip) == 'string' then
                    menuItem:SetTooltip(
                        function(tt)
                            GameTooltip_SetTitle(tt, item.text)
                            GameTooltip_AddNormalLine(tt, item.tooltip)
                        end)
                end
            else
                menuItem = rootDescription:CreateButton(item.text)
            end
            if #item > 0 then
                ArgsGenerate(dropdown, menuItem, item)
            end
        end
    end
end


--[[------------------------------------------------------------------------]]--

LiteMountRuleEditConditionMixin = { }

local function ConditionTypeGenerate(dropdown, rootDescription)
    local parent = dropdown:GetParent()

    rootDescription:SetScrollMode(GetScrollExtent())

    rootDescription:CreateCheckbox(NONE:upper(),
            function () return parent:GetType() == nil end,
            function () parent:SetType(nil) return MenuResponse.CloseAll end
        )

    rootDescription:CreateSpacer()

    for _, item in ipairs(LM.Conditions:GetConditions()) do
        local function checked() return item.condition == parent:GetType() end
        local function set() parent:SetType(item.condition) return MenuResponse.CloseAll end
        rootDescription:CreateCheckbox(item.name, checked, set)
    end

    rootDescription:CreateSpacer()

    rootDescription:CreateCheckbox(ADVANCED_LABEL,
            function () return parent:GetType() == "advanced" end,
            function () parent:SetType("advanced") return MenuResponse.CloseAll end
        )
end

local function ConditionArgGenerate(dropdown, rootDescription)
    local argType = dropdown:GetParent().type
    local values = LM.Conditions:ArgsMenu(argType)
    if values then
        ArgsGenerate(dropdown, rootDescription, values)
    end
end

local function ConditionNegatedClick(self)
    self:GetParent().isNegated = self:GetChecked()
end

function LiteMountRuleEditConditionMixin:GetType(arg)
    return self.type
end

function LiteMountRuleEditConditionMixin:SetCondition(condition)
    if not condition then
        self.type = nil
        self.arg = nil
        self.isNegated = nil
        return
    end

    if condition.op == 'NOT' then
        self.isNegated = true
        condition = condition.conditions[1]
    else
        self.isNegated = nil
    end

    local info = LM.Conditions:GetCondition(condition.condition)
    if info and info.name then
        self.type = condition.condition
        self.arg = condition:ToString():sub(2,-2)
    else
        self.type = "advanced"
        self.arg = condition:ToString():sub(2,-2)
    end
end

local function ConditionOnTextChanged(self)
    local parent = self:GetParent()
    local text = self:GetText()
    if text == "" then
        parent:SetArg(nil)
    else
        if parent.type == 'advanced' then
            parent:SetArg(text)
        else
            parent:SetArg(parent.type..':'..text)
        end
    end
end

local conditionHelp = DISABLED_FONT_COLOR:WrapTextInColorCode(NONE:upper())

function LiteMountRuleEditConditionMixin:RefreshDisplay()
    local info = LM.Conditions:GetCondition(self.type)

    self.Negated:SetChecked(self.isNegated)

    if not self.type then
        self.TypeDropDown:SetText(conditionHelp)
        self.ArgDropDown:Hide()
        self.ArgText:Hide()
    elseif self.type == "advanced" then
        self.TypeDropDown:SetText(ADVANCED_LABEL)
        self.ArgText:SetText(self.arg or "")
        self.ArgText:Show()
        self.ArgDropDown:Hide()
    elseif info.textentry then
        self.TypeDropDown:SetText(info.name)
        if self.arg then
            local _, text = strsplit(':', self.arg)
            self.ArgText:SetText(text or "")
        else
            self.ArgText:SetText("")
        end
        self.ArgText:Show()
        self.ArgDropDown:Hide()
    elseif info.menu then
        self.TypeDropDown:SetText(info.name)
        if self.arg then
            local _, text = LM.Conditions:ToDisplay(self.arg)
            self.ArgDropDown:SetText(text)
        else
            self.ArgDropDown:SetText("")
        end
        self.ArgDropDown:Show()
        self.ArgText:Hide()
    else
        self.TypeDropDown:SetText(info.name)
        self.ArgDropDown:Hide()
        self.ArgText:Hide()
    end
end

function LiteMountRuleEditConditionMixin:SetType(type)
    if self.type ~= type then
        self.arg = nil
    end
    self.type = type
    self:GetParent():RefreshDisplay()
end

function LiteMountRuleEditConditionMixin:SetArg(arg)
    self.arg = arg
    self:GetParent():RefreshDisplay()
end

function LiteMountRuleEditConditionMixin:OnLoad()
    self.NumText:SetText(self:GetID())
    self.Negated:SetScript('OnClick', ConditionNegatedClick)
    self.TypeDropDown:SetupMenu(ConditionTypeGenerate)
    self.ArgDropDown:SetupMenu(ConditionArgGenerate)
    self.ArgText:SetScript('OnTextChanged', ConditionOnTextChanged)
end


--[[------------------------------------------------------------------------]]--

LiteMountRuleEditActionMixin = {}

local function ActionTypeGenerate(dropdown, rootDescription)
    rootDescription:SetScrollMode(GetScrollExtent())

    local parent = dropdown:GetParent()
    for _,item in ipairs(LM.Actions:GetActions()) do
        local text = LM.Actions:ToDisplay(item)
        local ttTitle = item.text
        local ttText = LM.Actions:GetDescription(item)
        local function checked() return parent.type == item end
        local function set() dropdown:GetParent():SetType(item) return MenuResponse.Close end
        local button = rootDescription:CreateCheckbox(text, checked, set)
        local function tt(tooltip)
            GameTooltip_SetTitle(tooltip, ttTitle)
            GameTooltip_AddNormalLine(tooltip, ttText)
        end
        button:SetTooltip(tt)
    end
end

local function ActionTypeButtonOnEnter(button)
    local parent = button:GetParent()
    if parent.type then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:AddLine(LM.Actions:GetDescription(parent.type), 1, 1, 1, true)
        GameTooltip:Show()
    end
end

local function ActionOnTextChanged(self)
    local text = self:GetText()
    if text == "" then
        self:GetParent():SetArg(nil)
    else
        self:GetParent():SetArg(text)
    end
end

local function ActionArgGenerate(dropdown, rootDescription)
    local argType = dropdown:GetParent().type
    local values = LM.Actions:ArgsMenu(argType)
    if values then
        ArgsGenerate(dropdown, rootDescription, values)
    end
end

function LiteMountRuleEditActionMixin:SetArg(arg)
    self.arg = arg
    self:GetParent():RefreshDisplay()
end

function LiteMountRuleEditActionMixin:SetType(type)
    if self.type ~= type then
        self.type = type
        self.arg = nil
    end
    self:GetParent():RefreshDisplay()
end

local actionHelp = DISABLED_FONT_COLOR:WrapTextInColorCode(LFGWIZARD_TITLE)

function LiteMountRuleEditActionMixin:RefreshDisplay()
    if not self.type then
        self.TypeDropDown:SetText(actionHelp)
        self.ArgDropDown:Hide()
        self.ArgText:Hide()
        return
    end

    local args = LM.RuleArguments:Get(self.arg)
    local actionText, argText = LM.Actions:ToDisplay(self.type, args)

    self.TypeDropDown:SetText(actionText)

    local inputType = LM.Actions:GetInputType(self.type)

    if inputType == 'text' then
        self.ArgText:SetText(self.arg or '')
        self.ArgText:Show()
        self.ArgDropDown:Hide()
    elseif inputType == 'menu' then
        self.ArgDropDown:SetText(argText or "")
        self.ArgDropDown:Show()
        self.ArgText:Hide()
    else
        self.ArgText:Hide()
        self.ArgDropDown:Hide()
    end
end

function LiteMountRuleEditActionMixin:OnLoad()
    self.TypeDropDown:SetupMenu(ActionTypeGenerate)
    self.TypeDropDown:SetScript('OnEnter', ActionTypeButtonOnEnter)
    self.TypeDropDown:SetScript('OnLeave', GameTooltip_Hide)
    self.ArgDropDown:SetupMenu(ActionArgGenerate)
    self.ArgText:SetScript('OnTextChanged', ActionOnTextChanged)
end

--[[------------------------------------------------------------------------]]--

LiteMountRuleEditMixin = {}

function LiteMountRuleEditMixin:IsValidCondition(n)
    local cFrame = self.Conditions[n]
    if not cFrame.type then
        return true
    end
    if cFrame.arg then
        return LM.Conditions:IsValidCondition(cFrame.arg)
    end
    local info = LM.Conditions:GetCondition(cFrame.type)
    if not info then
        return false
    elseif info.menu and not cFrame.arg then
        return false
    else
        return true
    end
end

function LiteMountRuleEditMixin:IsValidAction()
    local info = LM.Actions:GetAction(self.Action.type)
    if not info then
        return false
    elseif not self.Action.arg and (info.argType ~= 'none' and info.argType ~= 'valueOrNone') then
        return false
    else
        return true
    end
end

function LiteMountRuleEditMixin:IsValidRule()
    if not self:IsValidAction() then return false end
    for i = 1, #self.Conditions do
        if not self:IsValidCondition(i) then return false end
    end
    return true
end

function LiteMountRuleEditMixin:MakeRule()
    if not self:IsValidRule() then return end

    local ruleTexts = { self.Action.type }

    local cTexts =  {}
    for _,cFrame in ipairs(self.Conditions) do
        if cFrame.type then
            if cFrame.isNegated then
                table.insert(cTexts, "no" .. (cFrame.arg or cFrame.type))
            else
                table.insert(cTexts, cFrame.arg or cFrame.type)
            end
        end
    end

    if #cTexts > 0 then
        table.insert(ruleTexts, '[' .. table.concat(cTexts, ',') .. ']')
    end

    -- This is super ugly. Support mounts with commas and slashes in the name.
    -- Note that there is no way for a mount to have a double quote in the
    -- name (neither here nor in the rule parsing).

    if self.Action.arg == nil then
        -- ok
    elseif self.Action.arg:find('[,/]') then
        table.insert(ruleTexts, '"' .. self.Action.arg .. '"')
    else
        table.insert(ruleTexts, self.Action.arg)
    end

    return table.concat(ruleTexts, ' ')
end

function LiteMountRuleEditMixin:Cancel()
    self:Hide()
end

function LiteMountRuleEditMixin:Okay()
    if self.callback then
        local rule = self:MakeRule()
        if rule then
            self.callback(self.callbackFrame, rule)
        end
    end
    self:Hide()
end

function LiteMountRuleEditMixin:SetCallback(callback, frame)
    self.callback = callback
    self.callbackFrame = frame
end

function LiteMountRuleEditMixin:Clear()
    for _,cFrame in ipairs(self.Conditions) do
        cFrame:SetCondition(nil)
    end
    self.Action.type = nil
    self.Action.arg = nil
end

function LiteMountRuleEditMixin:SetRule(ruletext)
    local rule = LM.Rule:ParseLine(ruletext)

    local conditions = rule.conditions:GetSimpleConditions()

    for i,cFrame in ipairs(self.Conditions) do
        if conditions[i] then
            cFrame:SetCondition(conditions[i])
        else
            cFrame:SetCondition(nil)
        end
    end

    self.Action.type = rule.action
    self.Action.arg = rule.args[1]
end

function LiteMountRuleEditMixin:RefreshDisplay()
    self.Action:RefreshDisplay()
    LM.tMap(self.Conditions, function (f) f:RefreshDisplay() end)

    if self:IsValidRule() then
        self.OkayButton:Enable()
    else
        self.OkayButton:Disable()
    end
    LiteMountPopOverPanelMixin.RefreshDisplay(self)
end

function LiteMountRuleEditMixin:OnLoad()
    for i = 2, #self.Conditions do
        self.Conditions[i]:SetPoint('TOPLEFT', self.Conditions[i-1], 'BOTTOMLEFT', 0, -4)
        self.Conditions[i]:SetPoint('RIGHT', self.Conditions[i-1], 'RIGHT')
    end
    LiteMountPopOverPanelMixin.OnLoad(self)
end

function LiteMountRuleEditMixin:OnHide()
    self.callback = nil
    self.callbackFrame = nil
    LiteMountPopOverPanelMixin.OnHide(self)
end
