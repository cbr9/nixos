$env.CARAPACE_LENIENT = 1

let fish_completer = {|spans|
    fish --command $"complete '--do-complete=($spans | str replace --all "'" "\\'" | str join ' ')'"
    | from tsv --flexible --noheaders --no-infer
    | rename value description
    | update value {|row|
      let value = $row.value
      let need_quote = ['\' ',' '[' ']' '(' ')' ' ' '\t' "'" '"' "`"] | any {$in in $value}
      if ($need_quote and ($value | path exists)) {
        let expanded_path = if ($value starts-with ~) {$value | path expand --no-symlink} else {$value}
        $'"($expanded_path | str replace --all "\"" "\\\"")"'
      } else {$value}
    }
}

let carapace_completer = {|spans|
  let out = carapace $spans.0 nushell ...$spans
  if ($out | is-empty) { return [] }
  $out
  | from json
  | if ($in | default [] | where value =~ '^-.*ERR$' | is-empty) { $in } else { [] }
}

let completer = {|spans|
  let cmd = $spans | first
  let alias_rows = scope aliases | where name == $cmd
  let expanded_alias = if ($alias_rows | is-empty) { null } else { $alias_rows | first | get expansion }
  let spans = if $expanded_alias != null {
    $spans | skip 1 | prepend ($expanded_alias | split row " " | take 1)
  } else {
    $spans
  }

  let fish_result = try { do $fish_completer $spans } catch { [] }
  if ($fish_result | is-empty) {
    try { do $carapace_completer $spans } catch { [] }
  } else {
    $fish_result
  }
}

$env.config.completions.algorithm = "fuzzy"
$env.config.completions.external.enable = true
$env.config.completions.external.completer = $completer
