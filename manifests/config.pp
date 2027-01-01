# @summary Configuration for zram_generator entries
# @api private
#
class zram_generator::config (
  Stdlib::Absolutepath $config_dir = $zram_generator::config_dir,
) {
  file { $config_dir:
    ensure  => directory,
    owner   => root,
    group   => root,
    purge   => true,
    mode    => '0755',
    recurse => true,
  }

  # Remove device files written to the vendor directory by older versions of this module
  $legacy_config_dir = '/usr/lib/systemd/zram-generator.conf.d'
  if $config_dir != $legacy_config_dir {
    tidy { $legacy_config_dir:
      recurse => 1,
      matches => ['zram[0-9]*.conf'],
      notify  => Class['zram_generator::service'],
    }
  }
}
