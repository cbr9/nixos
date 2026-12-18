{ config, lib, ... }:
with lib;
let
  userName = config.my.user.name;
  baseDataPath = "${config.my.storage.dataDir}/${userName}";

  defaultApplications = {
    browser = "google-chrome.desktop";
    videoPlayer = "vlc.desktop";
    documentViewer = "org.gnome.Papers.desktop";
    textEditor = "Helix.desktop";
    fileManager = "yazi.desktop";
    imageViewer = "org.gnome.Loupe.desktop";
  };

  userDirs = [
    "Code"
    "Desktop"
    "Documents"
    "Downloads"
    "Music"
    "Pictures"
    "Public"
    "Templates"
    "Videos"
  ];

  # 1. System Level: Create the physical directories on the disk
  # This must be in systemd.tmpfiles (root) not systemd.user.tmpfiles
  generateDataFolders =
    folderNames:
    let
      baseRule = [ "d ${baseDataPath} 0755 ${userName} users -" ];
      childRules = map (name: "d ${baseDataPath}/${name} 0755 ${userName} users -") folderNames;
    in
    baseRule ++ childRules;

  # 2. User Level: Create symlinks in Home pointing to Data
  generateHomeSymlinks =
    folderNames: map (name: "L %h/${name} - - - - ${baseDataPath}/${name}") folderNames;

  # 3. XDG Config: Tell apps where these folders live
  generateUserDirs =
    folderNames:
    let
      xdgAttributeMapping = {
        Downloads = "download";
        Documents = "documents";
        Pictures = "pictures";
        Desktop = "desktop";
        Music = "music";
        Public = "publicShare";
        Templates = "templates";
        Videos = "videos";
      };
    in
    builtins.listToAttrs (
      builtins.concatLists (
        map (
          name:
          if xdgAttributeMapping ? ${name} then
            [
              {
                name = xdgAttributeMapping.${name};
                value = "${baseDataPath}/${name}";
              }
            ]
          else
            [ ]
        ) folderNames
      )
    );

in
{
  # --- SYSTEM CONFIGURATION ---
  # This runs as root and fixes your permission error
  systemd.tmpfiles.rules = generateDataFolders userDirs;

  # --- HOME MANAGER CONFIGURATION ---
  home-manager.users.${userName} = {
    # Create the symlinks in the user's home directory
    systemd.user.tmpfiles.rules = generateHomeSymlinks userDirs;

    xdg = {
      enable = true;
      userDirs = (generateUserDirs userDirs) // {
        enable = true;
        # Set to false because we are managing the symlinks via tmpfiles
        # and we don't want XDG to try (and fail) to create physical folders.
        createDirectories = false;
      };

      mimeApps = {
        enable = true;
        defaultApplications =
          let
            browserMimeTypes = [
              "text/html"
              "x-scheme-handler/http"
              "x-scheme-handler/https"
              "x-scheme-handler/about"
              "x-scheme-handler/unknown"
            ];
            videoMimeTypes = [
              "video/x-matroska"
              "video/mp4"
              "video/webm"
              "video/*"
            ];
            documentTypes = [ "application/pdf" ];
            textTypes = [
              "application/json"
              "text/plain"
              "text/markdown"
            ];
            imageTypes = [
              "image/jpeg"
              "image/png"
              "image/*"
            ];
            folderTypes = [ "inode/directory" ];
          in
          mkMerge [
            (genAttrs videoMimeTypes (_name: defaultApplications.videoPlayer))
            (genAttrs browserMimeTypes (_name: defaultApplications.browser))
            (genAttrs documentTypes (_name: defaultApplications.documentViewer))
            (genAttrs textTypes (_name: defaultApplications.textEditor))
            (genAttrs folderTypes (_name: defaultApplications.fileManager))
            (genAttrs imageTypes (_name: defaultApplications.imageViewer))
          ];
      };
    };
  };
}
