-- Editor script to space out selected regions by a duration given in seconds (floating point seconds allowed)
-- Tested with MixBus 10.2.3 and Ardour 8.6.0

-- TODO: This is still incomplete, it does work, but has glitches
-- TODO: There is a bug in this: if regions are distributed accross multiple tracks, things don't go right
-- The shifting of positons must be track-aware in order to work properly



ardour {
    ["type"]    = "EditorAction",
    name        = "Space out selected regions",
    license     = "MIT",
    author      = "Niels Ott painfully inspired by an LLM"
}


function factory ()

    -- Helper for showing an error message
    function ShowErrorPopup(message)
        local dlg = LuaDialog.Message ("Error - Space out selected regions", message, LuaDialog.MessageType.Error, LuaDialog.ButtonType.Close)
        dlg:run()
    end

  return function ()

    -- get selected regions from editor and moan if none or too few are selected.
    local regions = Editor:get_selection().regions:regionlist()

    if regions:empty() or regions:size() < 2 then
        ShowErrorPopup("Please select at least 2 regions.")
        return
    end

    -- Dialog asking for spacing between regions
    local dialog = LuaDialog.Dialog("Space out selected regions", {
        { type = "entry", key = "shift", title = "Space between regions in seconds (can be negative)", default = "1.0" }
    })

    local result = dialog:run()

    if not result then
        return -- User clicked cancel
    end

    local base_shift_sec = tonumber(result["shift"])

    if not base_shift_sec then
        ShowErrorPopup("Invalid number entered!")
        return
    end

    -- Convert shift from seconds to samples
    local sr = Session:nominal_sample_rate()
    local base_shift = base_shift_sec * sr



    -- Collect selected regions in a table
    local region_table = {}
    for r in regions:iter() do
        table.insert(region_table, r)
    end

    -- Sort table by positions
    table.sort(region_table, function(a, b)
        return a:position() < b:position()
    end)

    -- Register command / action to undo system
    Session:begin_reversible_command ("Space out selected regions")

    -- Do not shift first selected region
    local current_shift = 0

    for i, r in ipairs(region_table) do

        local pos = r:position()

        -- Undo system needs this
        r:to_stateful():clear_changes()

        -- Do the thing! Move the region!
        r:set_position(pos + Temporal.timecnt_t(current_shift))

        -- Feed undo system with this change
        Session:add_stateful_diff_command(r:to_statefuldestructible ())

        -- Re-compute shift for next region
        current_shift = current_shift + base_shift
    end

    -- make undo system put this into its history
    Session:commit_reversible_command (nil)

  end
end
