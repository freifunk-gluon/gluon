# Integration tests

QEMU/KVM-based mesh integration tests: real firmware images booted as
guests, wired into a mesh and driven over SSH.

From the top of the Gluon tree:

```sh
pip install -r tests/requirements.txt
sudo "$(command -v python)" -m gluon_qemu_testlab.runner \
    --search package --search packages --run-dir tests/run \
    --image output/images/factory/gluon-*-x86-64.img.gz
```

Tests live next to the package they exercise, in a `tests/` directory
holding a `.gluon_tests` marker file, and run when that package is
installed on the image.

The rig is [gluon-qemu-testlab](https://github.com/freifunk-gluon/gluon-qemu-testlab),
pinned in `requirements.txt`: `gluon_qemu_testlab.pynet` boots x86-64 images
in QEMU and drives them over SSH, `gluon_qemu_testlab.mesh` adds topologies,
protocol abstractions, attached clients, respondd and firewall helpers,
and its runner selects and runs the tests.

`docs/dev/tests.rst` has the rest: how tests are selected, how to run
them, and the API reference generated from these modules.
