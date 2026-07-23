function setup(config)
  -- Open the current revision's diff in diffnav.
  config.action("show diff in diffnav", function()
    local change_id = context.change_id()
    if not change_id or change_id == "" then
      flash({ text = "No revision selected", error = true })
      return
    end
    exec_shell(string.format("jj diff -r %q --git --color always | diffnav", change_id))
  end, { desc = "show diff in diffnav", key = "d", scope = "revisions" })


  -- Update stale workspace and refresh the revision list.
  config.action("update stale workspace", function()
    local _, err = jj("workspace", "update-stale")
    if err and err ~= "" then
      flash({ text = "update-stale failed: " .. err, error = true })
      return
    end
    revisions.refresh()
    flash("Workspace updated")
  end, { desc = "update stale workspace", key = "U", scope = "revisions" })

  -- Open the highlighted file in Helix, jumping to the first changed line.
  -- Triggered by pressing "e" in the details view (the file list for a commit).
  config.action("edit file", function()
    local file = context.file()
    if not file or file == "" then
      flash({ text = "No file selected", error = true })
      return
    end

    local function first_changed_lineno(git_diff)
      local in_hunk = false
      local lineno = 1
      for line in git_diff:gmatch("[^\n]+") do
        if line:sub(1, 3) == "@@ " then
          -- Parse the new-file start line from "@@ -a,b +c,d @@"
          local new_start = line:match("%+(%d+)")
          if new_start then
            lineno = tonumber(new_start)
            in_hunk = true
          end
        elseif in_hunk then
          local ch = line:sub(1, 1)
          if ch == "+" or ch == "-" then
            -- This is the first actual changed line
            return lineno
          elseif ch == " " then
            -- Context line: advance the new-file line counter
            lineno = lineno + 1
          else
            -- Diff header line (e.g. "diff --git", "index", "---", "+++")
            -- shouldn't appear inside a hunk, but reset just in case
            in_hunk = false
          end
        end
      end
      return 1
    end

    local diff = jj("diff", "--git", "-r", context.change_id(), file)
    local line_number = first_changed_lineno(diff)
    exec_shell(string.format("hx %q:%d", file, line_number))
  end, {
    scope = "revisions.details",
    key = "e",
    desc = "open file in editor at first diff line",
  })
end
