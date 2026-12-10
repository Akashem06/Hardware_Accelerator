## @file   test_smoke.py
#
#  @brief  Checks that the accelc package imports and its CLI runs
#
#  @date   2026-12-10
#  @author Aryan Kashem

import accelc
from accelc.cli import main


def test_version():
    assert accelc.__version__ == "0.0.1"


def test_cli_runs():
    assert main([]) == 0
