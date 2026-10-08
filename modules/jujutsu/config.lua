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

  -- Open the MR/PR of a bookmark on the highlighted revision in the browser.
  -- Uses glab for GitLab remotes and gh for GitHub remotes. The repo is passed
  -- explicitly via -R so it also works in non-colocated jj workspaces.
  config.action("open bookmark MR", function()
    local change_id = context.change_id()
    if not change_id or change_id == "" then
      flash({ text = "No revision selected", error = true })
      return
    end

    local out, err = jj(
      "log", "--no-graph", "-r", change_id, "-T",
      'local_bookmarks.map(|b| b.name() ++ "\\n").join("") ++ '
        .. 'remote_bookmarks.filter(|b| b.remote() != "git").map(|b| b.name() ++ "\\n").join("")'
    )
    if err and err ~= "" then
      flash({ text = "Failed to read bookmarks: " .. err, error = true })
      return
    end

    local bookmarks, seen = {}, {}
    for _, name in ipairs(split_lines(out or "")) do
      if not seen[name] then
        seen[name] = true
        table.insert(bookmarks, name)
      end
    end
    if #bookmarks == 0 then
      flash({ text = "No bookmarks on this revision", error = true })
      return
    end

    local bookmark = bookmarks[1]
    if #bookmarks > 1 then
      bookmark = choose({ options = bookmarks, title = "Open MR for bookmark" })
      if not bookmark then
        return
      end
    end

    local remotes_out = jj("git", "remote", "list")
    local remotes = {}
    for _, line in ipairs(split_lines(remotes_out or "")) do
      local name, url = line:match("^(%S+)%s+(%S+)")
      if name then
        remotes[name] = url
        table.insert(remotes, url)
      end
    end
    local remote_url = remotes.origin or remotes.upstream or remotes[1]
    if not remote_url then
      flash({ text = "No git remote configured", error = true })
      return
    end

    -- Normalize git@host:path.git / ssh://git@host:port/path.git / https://host/path.git
    local host, path
    local rest = remote_url:match("^%a[%w+.-]*://(.+)$")
    if rest then
      rest = rest:gsub("^[^/@]*@", "")
      host, path = rest:match("^([^/:]+)[^/]*/(.+)$")
    else
      host, path = remote_url:match("^[^@]+@([^:]+):(.+)$")
    end
    if not host then
      flash({ text = "Cannot parse remote URL: " .. remote_url, error = true })
      return
    end
    path = path:gsub("%.git$", ""):gsub("/$", "")

    local cmd
    if host == "github.com" then
      cmd = string.format("gh pr view --web -R %q %q", host .. "/" .. path, bookmark)
    else
      cmd = string.format("glab mr view --web -R %q %q", "https://" .. host .. "/" .. path, bookmark)
    end
    exec_shell(cmd .. " || { printf '\\nPress enter to continue'; read -r _; }")
  end, { desc = "open bookmark MR", key = "M", scope = "revisions" })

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
