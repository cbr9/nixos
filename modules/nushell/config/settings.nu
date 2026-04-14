$env.config = $env.config | merge {
  show_banner: false
  cursor_shape: { emacs: block }
  history: {
    max_size: 100000
    file_format: "sqlite"
    sync_on_enter: true
  }
}
