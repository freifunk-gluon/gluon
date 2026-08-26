#!/usr/bin/env python3
import sys
from gluon_qemu_testlab.pynet import *

a = Node()

start()

a.dbg(a.succeed("gluon-reconfigure"))

finish()
