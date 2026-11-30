-- Command-line access (`hs -c "..."`) for debugging/scripting
require("hs.ipc")

-- Auto-reload config when any .lua file in ~/.hammerspoon changes
local function reloadConfig(files)
    local doReload = false
    for _, file in pairs(files) do
        if file:sub(-4) == ".lua" then doReload = true end
    end
    if doReload then hs.reload() end
end
hs.pathwatcher.new(os.getenv("HOME") .. "/.hammerspoon/", reloadConfig):start()
-- init.lua is a symlink into ~/dotfiles, so also watch the folder it really lives in
local realConfigDir = hs.fs.pathToAbsolute(os.getenv("HOME") .. "/.hammerspoon/init.lua"):match("(.*/)")
if realConfigDir ~= os.getenv("HOME") .. "/.hammerspoon/" then
    hs.pathwatcher.new(realConfigDir, reloadConfig):start()
end

-- Work workspace setup: ⌃⌥⌘W
-- Opens Chrome (work profile) + a new iTerm window on the current Space
local WORK_CHROME_PROFILE = "Profile 3"  -- Chrome profile for work

hs.hotkey.bind({"ctrl", "alt", "cmd"}, "W", function()
    -- Chrome: new instance + new window with work profile, pre-loaded with
    -- Gmail and Google Calendar tabs.
    -- No `activate` — avoids macOS jumping to whichever Space a Chrome window is on.
    hs.execute(string.format(
        [[open -na "Google Chrome" --args --profile-directory="%s" --new-window https://mail.google.com https://calendar.google.com]],
        WORK_CHROME_PROFILE
    ))

    -- iTerm: create a new window WITHOUT `activate`. `activate` jumps to the Space
    -- holding iTerm's frontmost window; skipping it lets the new window land here.
    hs.osascript.applescript([[
        tell application "iTerm"
            create window with default profile
        end tell
    ]])

    -- Focus the new iTerm window on the current Space (visibleWindows is
    -- already filtered to the current Space, so this won't cause a switch).
    hs.timer.doAfter(0.35, function()
        local iterm = hs.application.find("iTerm2") or hs.application.find("iTerm")
        if iterm then
            local visible = iterm:visibleWindows()
            if #visible > 0 then visible[1]:focus() end
        end
    end)

    hs.alert.show("Work setup ⌃⌥⌘W")
end)

-- New iTerm window on the CURRENT Space: ⌃⌥⌘T
hs.hotkey.bind({"ctrl", "alt", "cmd"}, "T", function()
    -- Create a new window WITHOUT `activate`. `activate` jumps to the Space
    -- holding iTerm's frontmost window; skipping it lets the new window land here.
    hs.osascript.applescript([[
        tell application "iTerm"
            create window with default profile
        end tell
    ]])

    -- Focus the new iTerm window on the current Space (visibleWindows is
    -- already filtered to the current Space, so this won't cause a switch).
    hs.timer.doAfter(0.35, function()
        local iterm = hs.application.find("iTerm2") or hs.application.find("iTerm")
        if iterm then
            local visible = iterm:visibleWindows()
            if #visible > 0 then visible[1]:focus() end
        end
    end)

    hs.alert.show("New iTerm window ⌃⌥⌘T")
end)

-- Close all windows on the current screen: ⌃⌥⌘K
-- Useful before deleting a Space so windows are closed rather than shuffled
-- onto another Space. Only touches windows on the focused screen in the
-- current Space; asks for confirmation first since closing is destructive.
hs.hotkey.bind({"ctrl", "alt", "cmd"}, "K", function()
    local screen = hs.screen.mainScreen()
    -- visibleWindows() is already scoped to the current Space; filter to the
    -- focused screen and to standard, closable windows.
    local targets = {}
    for _, win in ipairs(hs.window.visibleWindows()) do
        if win:screen() == screen and win:isStandard() and not win:isFullScreen() then
            table.insert(targets, win)
        end
    end

    if #targets == 0 then
        hs.alert.show("No windows to close on this screen")
        return
    end

    local answer = hs.dialog.blockAlert(
        string.format("Close %d window(s) on this screen?", #targets),
        "This closes the windows so they don't move when you delete the Space.",
        "Close", "Cancel"
    )
    if answer ~= "Close" then return end

    for _, win in ipairs(targets) do
        win:close()
    end
    hs.alert.show(string.format("Closed %d window(s) ⌃⌥⌘K", #targets))
end)

-- Space labeling via SpaceName Spoon (github.com/ekalinin/SpaceName)
-- Shows the current Space's name (or numeric ID) in the menu bar; click it to
-- list/switch Spaces. Hotkeys match the ⌃⌥⌘ convention used above.
--   ⌃⌥⌘N → set/rename the current Space
--   ⌃⌥⌘M → show all Spaces (popup at the pointer)
local spaceName = hs.loadSpoon("SpaceName")
if spaceName then
    spaceName
        :start()
        :bindHotkeys({
            set  = {{"ctrl", "alt", "cmd"}, "N"},
            show = {{"ctrl", "alt", "cmd"}, "M"},
        })
end

-- Clipboard transforms, surfaced in the ⌃⌥⌘Space palette below.
-- Each entry takes the clipboard text and returns the rewritten text plus a
-- status note, or nil plus a reason. Add one by appending to this table — it
-- shows up in the palette automatically, no new hotkey or menubar item.
-- Global so it can also be driven from the shell: `hs -c "..."`.
clipboardTools = {}

clipboardTools.transforms = {
    {
        title = "Checkbox list (Graphite stack)",
        -- Graphite's "copy stack" puts one PR per line:
        --     [#4869 feat(cli): …](https://app.graphite.com/…) `+116/-15`
        -- PR/issue descriptions want a checkbox and a blank line between each:
        --     [ ] [#4869 feat(cli): …](https://app.graphite.com/…) `+116/-15`
        -- Idempotent: lines that already carry a checkbox are left alone.
        fn = function(text)
            local out = {}
            for line in (text .. "\n"):gmatch("(.-)\n") do
                local trimmed = line:match("^%s*(.-)%s*$")
                if trimmed ~= "" then
                    if not trimmed:match("^[-*]?%s*%[[ xX]%]") then
                        trimmed = "[ ] " .. trimmed
                    end
                    table.insert(out, trimmed)
                end
            end
            if #out == 0 then return nil, "No non-empty lines" end
            return table.concat(out, "\n\n"), string.format("%d line(s) → checkboxes", #out)
        end,
    },
}

-- Rewrite the clipboard in place with one transform.
function clipboardTools.run(transform)
    local text = hs.pasteboard.getContents()
    if not text or text:match("^%s*$") then
        hs.alert.show("Clipboard is empty")
        return
    end

    local result, note = transform.fn(text)
    if not result then
        hs.alert.show(note or "Nothing to convert")
        return
    end

    hs.pasteboard.setContents(result)
    hs.alert.show(note or transform.title)
end

-- Command palette: ⌃⌥⌘Space
-- A Spotlight-style picker over two kinds of entry:
--   • a running GUI app     → focuses it
--   • a clipboard transform → rewrites the clipboard in place
-- Type to filter across both, so the transforms cost no hotkey and no menubar
-- space; "check" is enough to land on the checkbox one.
--
-- Why app entries only FOCUS: on this macOS (Sequoia), every synthetic way to
-- move a window across Spaces is broken/blocked — hs.spaces.moveWindowToSpace
-- silently no-ops, synthetic Ctrl+Arrow is ignored by WindowServer, and a
-- drag-held window won't follow gotoSpace. So instead of MOVING the window
-- here, we rely on the app's windows already being visible on this Space via
-- macOS's native "Assign To → All Desktops" (right-click the app's Dock icon →
-- Options). For an All-Desktops app, focus() raises it in place with no Space
-- switch and no new window. For apps NOT set that way, this behaves like a
-- normal focus.
local function summonApp(app)
    if not app then return end
    local win = app:mainWindow()
    if win then win:focus() else app:activate() end
end

local paletteChooser = hs.chooser.new(function(choice)
    if not choice then return end
    if choice.transform then
        clipboardTools.run(clipboardTools.transforms[choice.transform])
    else
        summonApp(hs.application.applicationForPID(choice.pid))
    end
end)
paletteChooser:placeholderText("Summon an app or transform the clipboard…")

-- Rebuild each time it's shown: the app list is whatever is running now.
local function refreshPaletteChoices()
    local choices = {}

    -- Transforms first — there are few of them, and typing filters anyway.
    for index, transform in ipairs(clipboardTools.transforms) do
        table.insert(choices, {
            text      = transform.title,
            subText   = "Clipboard transform",
            transform = index,
        })
    end

    local apps = {}
    for _, app in ipairs(hs.application.runningApplications()) do
        -- kind() == 1 → normal GUI app (skips menubar agents/daemons/helpers).
        if app:kind() == 1 and app:name() then
            table.insert(apps, {
                text    = app:name(),
                subText = app:bundleID(),
                pid     = app:pid(),
                image   = hs.image.imageFromAppBundle(app:bundleID() or ""),
            })
        end
    end
    table.sort(apps, function(a, b) return a.text:lower() < b.text:lower() end)

    for _, app in ipairs(apps) do table.insert(choices, app) end
    paletteChooser:choices(choices)
end

hs.hotkey.bind({"ctrl", "alt", "cmd"}, "space", function()
    refreshPaletteChoices()
    paletteChooser:show()
end)

hs.alert.show("Hammerspoon config loaded")
