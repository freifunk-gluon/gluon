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

Gluon decides the channel of each 5 GHz radio in the following order:

1.  If the node owner preserves the channels (see `Upgrade behaviour`_), Gluon does not
    change the channel settings of the radio.
2.  In outdoor mode, the radio chooses its channel automatically from
    ``outdoor_chanlist`` and does not mesh. If the site.conf does not contain this list,
    the radio chooses its channel by the rules of step 4.
3.  A radio that supports the channel configured in the site.conf uses this channel.
4.  Any other radio chooses its channel automatically and does not mesh. In countries
    with the harmonised EU/CEPT rules (e.g. Germany, but not the United Kingdom), it
    chooses from the best channels of the ranking below. In other countries, it may use
    any channel it supports.

A radio that chooses its channel automatically does so when it starts. If Gluon finds
no usable channel for a radio, it disables the radio.

Channel ranking
^^^^^^^^^^^^^^^

The ranking applies in the EU/CEPT countries when there is no list from the site. This
is the case outside of outdoor mode for a radio that does not support the channel
configured in the site.conf, and in outdoor mode on a site without ``outdoor_chanlist``.

====  ================  ================================================
Rank  Channels          Drawback
====  ================  ================================================
1     36-48             indoor only
2     52-64             indoor only, radar detection (DFS)
3     100-116, 132-140  radar detection (DFS)
4     120-128           radar detection with a 10 minute wait before use
5     149-173           25 mW transmit power
====  ================  ================================================

Gluon selects the channels of the best rank that the radio supports. It reduces the
channel width if this allows a better rank. For example, a radio that supports only the
channels 116-128 uses channel 116 at 20 MHz instead of 116-128 at 80 MHz. In outdoor
mode, the indoor-only ranks are skipped. Channels which are not in the table are
never used. This includes channel 144, which crosses the band edge at 5725 MHz. Linux
allows it, but only with radar detection and 25 mW transmit power.

Outdoor channel list
^^^^^^^^^^^^^^^^^^^^

In outdoor mode, ``outdoor_chanlist`` is a strict limit in all countries. The radio
only uses channels from the list. A wide channel is only used if the list contains all
of the 20 MHz channels it covers. Gluon uses the widest channel width up to the
configured one for which the list contains a complete bonded channel that the radio
supports.

The ranking does not apply to the list, so the site decides, for example, whether the
weather radar channels 120-128 can be used. In the EU/CEPT countries, Gluon removes the
indoor-only channels and the channels which are not in the table above.

A radio that supports no usable channel in the list is disabled.

Radar detection
^^^^^^^^^^^^^^^

If Gluon restricts a radio to a list of channels, it determines this list when the
configuration is applied. After a radar detection, the radio switches to another channel
of the same width in the list. With a wide channel width, the list may contain only a
single bonded channel, e.g. 100-112 at 80 MHz. The radio then has no channel to switch
to, and a radar detection takes it off the air for 30 minutes. A smaller channel width
leaves more channels to switch to.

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
