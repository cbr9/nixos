let keybindings = [
    {
        name: edit_command_buffer
        modifier: control
        keycode: char_e
        mode: emacs
        event: { send: OpenEditor }
    }
    {
        name: accept_autosuggestion
        modifier: alt
        keycode: char_l
        mode: emacs
        event: { send: HistoryHintComplete }
    }
]

$env.config = $env.config | upsert keybindings $keybindings
