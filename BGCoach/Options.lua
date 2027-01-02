-- Settings, and the few things you need to know. Opens with /bgc config, the gear on the windows, the addon list at the
-- minimap, or Options > AddOns.
local _, ns = ...
local UI, R = ns.UI, ns.Rules
local O = {}
ns.Options = O
local ICON = "Interface\\Icons\\INV_Misc_Book_09"

local HELP = {
  { "You click, it talks", "The game does not let addons chat in a battleground. Every line waits on a button until you click it, or press the key you gave it under Options > Keybindings > BG Coach." },
  { "Before the gates open", "Click the message box until it says \"All sent\". The plan goes to chat, then one line per raid group. The key players (carrier and healer, guards, defenders) get a whisper that explains their job." },
  { "During the match", "The window says what to do next and why. In combat the game locks the message box, so click the icon that lights up. The buttons at the top right shrink the window to one button that sends the same advice, or close it. /bgc brings it back." },
  { "One coach per team", "If somebody else already sent a plan, click \"You coach\" to step back. Everyone can use the callouts." },
  { "Finding a group", "List yourself for a battleground in the Group Finder and the group builder opens. It shows which roles are missing and who answered. Addons can't fill in the listing, so use Copy text for the comment." },
}

local function apply() if ns.Panel.built then ns.Panel.refresh(); ns.Group.update() end end
local function flag(key) return function() return ns.db[key] end, function(v) ns.db[key] = v; apply() end end

local function build()
  local f = UI.window("BGCoachOptions", "BG Coach", ICON, 640, 505, "options", 0, 40)
  O.frame = f
  local P = UI.PAD
  local a, h = UI.inset(f), UI.inset(f)
  a:SetPoint("TOPLEFT", 8, -60); a:SetSize(306, 409)
  h:SetPoint("TOPLEFT", 320, -60); h:SetSize(312, 409)
  local ta, th = UI.text(f, "GameFontNormalLarge"), UI.text(f, "GameFontNormalLarge")
  ta:SetPoint("TOPLEFT", 66, -34); ta:SetText("Settings"); th:SetPoint("TOPLEFT", 326, -34); th:SetText("How it works")

  f.checks, f.drops = {}, {}
  local y = -8
  local function check(label, tip, get, set)
    local c = UI.check(a, label, tip, get, set)
    c:SetPoint("TOPLEFT", 8, y); y = y - 27
    f.checks[#f.checks + 1] = c
  end
  check("Open the group builder when I list myself", "When you list yourself or your group for Warsong Gulch, Arathi Basin or Darkspear Islands in the Group Finder.", flag("autoOpen"))
  check("Callout buttons", "INC, SAFE and OPEN for every base, and where the enemy carrier is.", flag("calls"))
  check("Warning sound for urgent advice", nil, flag("sound"))
  check("Name the addon behind the plan", "Adds \"" .. ns.Teams.NOTE:gsub("^ ", "") .. "\" to the plan, once per match. It tells others where the plan comes from, and other users that somebody already coaches.", flag("note"))
  check("Lock the windows", "So that you don't drag them by accident.", flag("locked"))
  check("Shrink the match window to one button", "The button sends the same advice. In combat it can't change, so open the window for the play icons. There is also a key for it under Options > Keybindings.", flag("mini"))
  check("Arrange the raid groups before a match", "Only when you lead the raid and coach. Every team becomes one raid group, so that the orders can say GROUP 1 instead of five names. Parties stay together where possible.", flag("arrange"))
  y = y - 8
  local function drop(label, options, get, set)
    local t = UI.text(a, "GameFontNormal"); t:SetPoint("TOPLEFT", 14, y - 6); t:SetText(label)
    local d = UI.dropdown(a, 160, options, get, set); d:SetPoint("TOPLEFT", 136, y)
    y = y - 30
    f.drops[#f.drops + 1] = d
  end
  drop("Tell the team", function() return ns.Teams.BRIEF end, function() return ns.db.brief end, function(v) ns.Teams.setBrief(v) end)
  for _, bg in ipairs({ "WSG", "AB", "DI" }) do
    drop(R[bg].name, function() return ns.Panel.plans(bg) end, function() return ns.db.plan[bg] end, function(i) ns.Panel.setPlan(bg, i) end)
  end
  drop("Window size", function() return { { 0.8, "80%" }, { 0.9, "90%" }, { 1, "100%" }, { 1.1, "110%" }, { 1.25, "125%" }, { 1.5, "150%" } } end,
    function() return ns.db.scale end, function(v) ns.db.scale = v; apply(); f.place() end)
  drop("Wording", function() return { { "auto", "Automatic" }, { "premade", "Jargon (premade)" }, { "strangers", "Plain (strangers)" } } end,
    function() return ns.db.wording end, function(v) ns.db.wording = v; apply() end)

  local last = h
  for i, x in ipairs(HELP) do
    local t, b = UI.text(h, "GameFontNormal"), UI.text(h, "GameFontHighlightSmall", 288)
    if i == 1 then t:SetPoint("TOPLEFT", h, "TOPLEFT", P, -12) else t:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10) end
    t:SetText(x[1])
    b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3); b:SetText(x[2])
    last = b
  end

  local function foot(label, w, x, fn, tip)
    local b = UI.button(f, label, w, fn); b:SetPoint("BOTTOMLEFT", x, 8)
    if tip then UI.tip(b, function() return label, tip end) end
  end
  foot("Group builder", 108, 10, function() ns.Group.toggle() end)
  foot("Reset positions", 112, 121, function() ns.db.pos = {}; apply(); f.place() end)
  foot("Your own plan", 88, 236, function() ns.Custom.toggle() end, "Write your own plan: what each raid group does, and the messages they get.")
  local see = UI.text(f, "GameFontNormalSmall"); see:SetPoint("BOTTOMLEFT", 326, 14); see:SetText("Preview:")
  for i, b in ipairs({ { "wsg", "Warsong" }, { "ab", "Arathi" }, { "di", "Darkspear" } }) do
    foot(b[2], 78, 376 + (i - 1) * 82, function() ns.Panel.test(b[1]) end, "A made-up match. Only you see the messages. Click again for the next situation, /bgc test off to stop.")
  end
end

function O.sync()
  local f = O.frame
  if not (f and f:IsShown()) then return end
  for _, c in ipairs(f.checks) do c.sync() end
  for _, d in ipairs(f.drops) do d.sync() end
end
function O.toggle()
  if not ns.Panel.built then ns.print("still loading, try again after combat") return end
  if not O.frame then build() end
  if O.frame:IsShown() then O.frame:Hide() return end
  O.frame.place(); O.frame:Show(); O.sync()
end

-- the addon list at the minimap (named in the .toc): left click the group builder, right click the settings
function BGCoach_OnAddonCompartmentClick(_, button)
  if button == "RightButton" then ns.run(O.toggle) else ns.run(ns.Group.toggle) end
end

-- Options > AddOns: a short page with a button, because a page there can't also be a window of its own
ns.on("PLAYER_LOGIN", function()
  if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
  local page = CreateFrame("Frame"); page:Hide()
  local t = UI.text(page, "GameFontNormalLarge"); t:SetPoint("TOPLEFT", 16, -16); t:SetText("BG Coach")
  local d = UI.text(page, "GameFontHighlight", 560); d:SetPoint("TOPLEFT", 16, -42)
  d:SetText("Battleground strategy, team assignments, callouts and a group builder for Warsong Gulch, Arathi Basin and Darkspear Islands.")
  local b = UI.button(page, "Settings and help", 160, function() ns.run(O.toggle) end); b:SetPoint("TOPLEFT", 16, -84)
  Settings.RegisterAddOnCategory((Settings.RegisterCanvasLayoutCategory(page, "BG Coach")))
end)
