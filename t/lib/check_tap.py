# -*- coding: UTF-8 -*-

try:
    from tap.runner import TAPTestRunner
except ImportError as e:
    print("E: tap.runner: %s: %s" % (type(e).__name__, e))
