lib: module:
lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule module);
}
