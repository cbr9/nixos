{ pkgs, lib }:
let
  results = lib.runTests {
    testGet1PasswordAgentDisabled = {
      expr = lib.get1PasswordAgent {
        enable = false;
        homeDir = "/home/alice";
      };
      expected = "";
    };

    testGet1PasswordAgentDefaultDisabled = {
      expr = lib.get1PasswordAgent {
        homeDir = "/home/alice";
      };
      expected = "";
    };

    testGet1PasswordAgentLinux = {
      expr = lib.get1PasswordAgent {
        enable = true;
        homeDir = "/home/alice";
        isDarwin = false;
      };
      expected = "/home/alice/.1password/agent.sock";
    };

    testGet1PasswordAgentDarwin = {
      expr = lib.get1PasswordAgent {
        enable = true;
        homeDir = "/Users/alice";
        isDarwin = true;
      };
      expected = "/Users/alice/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
    };

    testGetFilesFromDir = {
      expr = builtins.sort builtins.lessThan (lib.getFilesFromDir ../modules/fish/themes);
      expected = [ "gruvbox.fish" ];
    };

    testCreateSymlinksForDirectory = {
      expr = lib.createSymlinksForDirectory {
        sourceDir = ../modules/fish/themes;
        targetRelativePath = ".config/fish/themes";
      };
      expected = {
        ".config/fish/themes/gruvbox.fish" = {
          source = "${../modules/fish/themes}/gruvbox.fish";
          force = true;
        };
      };
    };
  };
in
if results == [ ] then
  pkgs.runCommand "lib-unit" { } ''
    touch "$out"
  ''
else
  throw "lib unit tests failed:\n${builtins.toJSON results}"
