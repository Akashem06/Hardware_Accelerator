## @file   cli.py
#
#  @brief  Command line entry point for accelc
#
#  @date   2026-12-10
#  @author Aryan Kashem

import argparse

from accelc import __version__


def main(argv=None):
    """
    @brief  Parse arguments and run the requested command
    @param  argv Argument list, defaults to sys.argv
    @return Process exit code
    """
    parser = argparse.ArgumentParser(prog="accelc", description="Accelerator model compiler")
    parser.add_argument("--version", action="version", version=f"accelc {__version__}")
    parser.parse_args(argv)
    parser.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
