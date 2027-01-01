# frozen_string_literal: true

require 'spec_helper'
describe 'zram_generator' do
  on_supported_os.each do |os, facts|
    context "on #{os}" do
      let(:facts) do
        facts
      end

      context 'with defaults for all parameters' do
        it { is_expected.to compile }
        it { is_expected.to contain_class('zram_generator::install') }
        it { is_expected.to contain_class('zram_generator::config') }
        it { is_expected.to contain_class('zram_generator::service') }
        it { is_expected.to contain_exec('generate_zram_units').with_refreshonly(true) }
        it { is_expected.to contain_file('/etc/systemd/zram-generator.conf.d').with_ensure('directory').with_purge(true) }
        it { is_expected.to contain_tidy('/usr/lib/systemd/zram-generator.conf.d').with_matches(['zram[0-9]*.conf']).that_notifies('Class[zram_generator::service]') }

        if facts[:os]['family'] == 'Debian'
          it { is_expected.to contain_package('systemd-zram-generator').with_ensure('installed') }
        else
          it { is_expected.to contain_package('zram-generator').with_ensure('installed') }
        end

        it { is_expected.to have_zram_generator__zram_resource_count(0) }

        if facts[:os]['name'] == 'Archlinux'
          it { is_expected.not_to contain_package('zram-generator-defaults') }
        else
          it { is_expected.to contain_package('zram-generator-defaults').with_ensure('absent') }
        end

        context 'with install_defaults absent' do
          let(:params) do
            {
              install_defaults: 'absent',
              manage_defaults_package: true,
            }
          end

          it { is_expected.to contain_package('zram-generator-defaults').with_ensure('absent') }
        end

        context 'with install_defaults installed' do
          let(:params) do
            {
              install_defaults: 'installed',
              manage_defaults_package: true,
            }
          end

          it { is_expected.to contain_package('zram-generator-defaults').with_ensure('installed') }
        end

        context 'without defaults package' do
          let :params do
            {
              manage_defaults_package: false,
            }
          end

          it { is_expected.not_to contain_package('zram-generator-defaults') }
        end

        context 'with config_dir set' do
          let(:params) do
            {
              config_dir: '/run/systemd/zram-generator.conf.d',
              zrams: { 'zram0' => {} },
            }
          end

          it { is_expected.to contain_file('/run/systemd/zram-generator.conf.d').with_ensure('directory') }
          it { is_expected.to contain_file('/run/systemd/zram-generator.conf.d/zram0.conf').with_ensure('file') }
          it { is_expected.to contain_tidy('/usr/lib/systemd/zram-generator.conf.d') }
        end

        context 'with config_dir set to the legacy directory' do
          let(:params) { { config_dir: '/usr/lib/systemd/zram-generator.conf.d' } }

          it { is_expected.to contain_file('/usr/lib/systemd/zram-generator.conf.d').with_ensure('directory') }
          it { is_expected.not_to contain_tidy('/usr/lib/systemd/zram-generator.conf.d') }
        end

        context 'with a hash of zrams specified' do
          let :params do
            {
              zrams: {
                'zram0' => {
                  'fs_type'     => 'ext4',
                  'mount_point' => '/run/mount',
                },
                'zram1' => {
                  'zram_size' => 1024,
                },
              },
            }
          end

          it { is_expected.to contain_zram_generator__zram('zram0').with_fs_type('ext4').with_mount_point('/run/mount') }

          it { is_expected.to contain_zram_generator__zram('zram1').with_zram_size('1024') }

          it { is_expected.to have_zram_generator__zram_resource_count(2) }
        end
      end
    end
  end
end
