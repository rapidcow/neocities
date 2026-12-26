# -*- coding: UTF-8 -*-

import sys

try:
    from tap.runner import TAPTestRunner
except ImportError as e:
    print("%s: tap.runner: %s: %s" % (sys.argv[0], type(e).__name__, e))
