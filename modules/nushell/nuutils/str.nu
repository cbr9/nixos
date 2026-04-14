export def "str strip-diacritics" [] {
  $in
  | str replace --all --regex '[áàäâãÁÀÄÂÃ]' 'a'
  | str replace --all --regex '[éèëêÉÈËÊ]' 'e'
  | str replace --all --regex '[íìïîÍÌÏÎ]' 'i'
  | str replace --all --regex '[óòöôõÓÒÖÔÕ]' 'o'
  | str replace --all --regex '[úùüûÚÙÜÛ]' 'u'
}
