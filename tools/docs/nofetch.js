/************************************************************************************************
 * @file   nofetch.js
 *
 * @brief  Node preload that hides the global fetch from the TerosHDL 2.0.3 documenter
 *
 * @date   2026-12-10
 * @author Aryan Kashem
 *
 * @details Its bundled web-tree-sitter loads the parser wasm with fetch when fetch exists, which
 *          fails for local files on Node 18 and newer. Without fetch it reads the file from disk.
 ************************************************************************************************/

delete globalThis.fetch;
