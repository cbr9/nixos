{ config, ... }:

{
  services.paperless = {
    enable = true;
    address = "0.0.0.0";
    port = 28981;
    dataDir = "${config.my.storage.dataDir}/paperless";
    database.createLocally = false;
    settings = {
      PAPERLESS_FILENAME_FORMAT = "{{ document_type }}/{{ correspondent }}/{{ created_year }}/{{ title }}";
      PAPERLESS_OCR_OUTPUT_TYPE = "pdf";
    };
  };
}
