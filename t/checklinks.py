# -*- coding: UTF-8 -*-
import unittest
from tap.runner import TAPTestRunner


class CheckLinks(unittest.TestCase):
    pass


if __name__ == '__main__':
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(CheckLinks)
    runner = TAPTestRunner()
    runner.set_stream(True)
    result = runner.run(suite)
    raise SystemExit(not result.wasSuccessful())
