WLAN configuration
==================

Gluon allows to configure 2.4GHz and 5GHz radios independently. The configuration
may include one or both of the two networks "client" (AP mode) and "mesh" (802.11s
mode), which can be used simultaneously. See :doc:`../user/site` for details on the
configuration.

Outdoor mode
------------

Configuring the node for outdoor use tunes the 5 GHz radio to a frequency and transmission power that conforms with the local regulatory requirements.
It also enables dynamic frequency selection (DFS; radar detection).
At the same time, mesh functionality is disabled as it requires neighbouring nodes to stay on the same channel permanently.

.. _wlan-channel-selection:

Automatic channel selection
---------------------------

A 5 GHz radio chooses its channel automatically in two cases:

* in outdoor mode
* if it does not support the channel configured in the site.conf

Gluon gives the radio a list of allowed channels, and the radio picks one of them
when it starts. If no channel is allowed, the radio is disabled.

In countries with the harmonised EU/CEPT rules (e.g. Germany, but not the United
Kingdom), Gluon ranks the channels as follows:

====  ================  ================================================
Rank  Channels          Drawback
====  ================  ================================================
1     36-48             indoor only
2     52-64             indoor only, radar detection (DFS)
3     100-116, 132-140  radar detection (DFS)
4     120-128           radar detection with a 10 minute wait before use
5     149-173           25 mW transmit power
====  ================  ================================================

The list contains the channels of the best rank that the radio supports. Gluon
reduces the channel width if this allows a better rank. For example, it prefers
channel 116 at 20 MHz over 116-128 at 80 MHz. In outdoor mode, the indoor-only
ranks are skipped. Channels which are not in the table, e.g. 144, are never used.

In outdoor mode, Gluon ranks the channels of ``outdoor_chanlist`` first. For
example, with ``'100-140'``, the weather radar channels 120-128 are only used if
no other channel of the list is usable. Channels outside of ``outdoor_chanlist``
are used if the radio supports none of its channels.

In other countries, the list is ``outdoor_chanlist`` in outdoor mode. Otherwise,
the radio may pick any channel it supports.

The list is fixed when the configuration is applied. After a radar detection, the
radio switches to another channel of the list. With a wide channel, the list may
contain a single channel only, e.g. 100-112 at 80 MHz. A radar detection then
takes the radio off the air for 30 minutes. A smaller channel width leaves more
channels to switch to.

Multiple radios per band
------------------------

Some devices have more than one radio on the same band, e.g. two 5 GHz radios which
support different channels. A radio that does not support the channel configured in
the site.conf does not mesh. It chooses its channel automatically instead, see
:ref:`wlan-channel-selection`.

When at least one enabled radio of a band does not mesh, it serves the clients of
this band, and the radios of the same band which mesh turn off their client network.

Upgrade behaviour
-----------------

For each of these networks, the site configuration may define a `disabled` flag (by
default, all configured networks are enabled). This flag is merely a default setting,
on upgrades the existing setting is always retained (as this setting may have been changed
by the user). This means that it is not possible to enable or disable an existing network
configurations during upgrades.

During upgrades the wifi channel of the 2.4GHz and 5GHz radio will be restored to the channel
configured in the site.conf. The channel width will be reset to Gluon's default. If you need to preserve
these settings during upgrades you can configure this via the uci section ``gluon-core.wireless``::

  uci set gluon.wireless.preserve_channels='1'

When channels should be preserved, toggling the outdoor mode will have no effect on the channel settings.
Therefore, the Outdoor mode settings won't be displayed in config mode.
Keep in mind that nodes running wifi interfaces on custom channels can't mesh with default nodes anymore!

Role Adjustments
----------------

Besides the :doc:`../features/configmode`, the used modes of each band can be configured using UCI on the node.

Enable Mesh on all interfaces using the 2.4GHz band:

.. code-block:: sh

  uci add_list gluon.band_2g.role='mesh'
  uci commit gluon

Disable Mesh on all interfaces using the 2.4GHz band:

.. code-block:: sh

  uci del_list gluon.band_2g.role='mesh'
  uci commit gluon

To apply this configuration change run:

.. code-block:: sh

  gluon-reconfigure && wifi reconf
