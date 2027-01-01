# frozen_string_literal: true

require 'spec_helper_acceptance'

# Run zram-generator and return its log. It skips containers unless
# ZRAM_GENERATOR_ROOT is set, and logs to /dev/kmsg, so bind a file over that.
def zram_generator_log
  shell('rm -rf /tmp/zram-units /tmp/kmsg && mkdir /tmp/zram-units && touch /tmp/kmsg')
  shell("unshare -m sh -c 'mount --bind /tmp/kmsg /dev/kmsg && " \
        "ZRAM_GENERATOR_ROOT=/ /usr/lib/systemd/system-generators/zram-generator /tmp/zram-units /tmp/zram-units /tmp/zram-units'")
  file('/tmp/kmsg').content
end

# EL8 base repos don't ship zram-generator
describe 'zram_generator', unless: fact('os.family') == 'RedHat' && fact('os.release.major') == '8' do
  context 'with default parameters' do
    before(:context) do
      shell('mkdir -p /usr/lib/systemd/zram-generator.conf.d && touch /usr/lib/systemd/zram-generator.conf.d/unmanaged.conf')
    end

    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          include zram_generator
        PUPPET
      end
    end

    describe package((fact('os.family') == 'Debian') ? 'systemd-zram-generator' : 'zram-generator') do
      it { is_expected.to be_installed }
    end

    describe file('/usr/lib/systemd/zram-generator.conf.d') do
      it { is_expected.to be_directory }
    end

    describe file('/usr/lib/systemd/zram-generator.conf.d/unmanaged.conf') do
      it { is_expected.not_to exist }
    end
  end

  context 'with zram devices' do
    # containers can't create zram devices, so only starting the units fails
    it 'applies with errors only from starting the units' do
      result = apply_manifest(<<~PUPPET, expect_failures: true)
        zram_generator::zram { 'zram0':
          zram_size             => 'ram / 2',
          compression_algorithm => 'zstd',
        }
        zram_generator::zram { 'zram1':
          zram_size   => 256,
          fs_type     => 'ext4',
          mount_point => '/run/zram1',
          options     => 'noatime',
        }
      PUPPET
      errors = result.stderr.lines.grep(%r{Error:})
      expect(errors).not_to be_empty
      expect(errors).to all(match(%r{dev-zram[01]\.swap}))
    end

    describe file('/usr/lib/systemd/zram-generator.conf.d/zram0.conf') do
      it { is_expected.to be_file }
      it { is_expected.to be_mode 644 }
      its(:content) { is_expected.to match %r{^\[zram0\]$} }
      its(:content) { is_expected.to match %r{^zram-size\s+= ram / 2$} }
      its(:content) { is_expected.to match %r{^swap-priority\s+= 100$} }
    end

    it 'is accepted by zram-generator' do
      log = zram_generator_log
      expect(log).to match %r{Creating unit file dev-zram0\.swap}
      expect(log).not_to match %r{unknown key}i
    end

    describe file('/tmp/zram-units/dev-zram0.swap') do
      its(:content) { is_expected.to match %r{^Priority=100$} }
      its(:content) { is_expected.to match %r{^Options=discard$} }
    end

    describe file('/tmp/zram-units/run-zram1.mount') do
      its(:content) { is_expected.to match %r{^Where=/run/zram1$} }
      its(:content) { is_expected.to match %r{^Options=noatime$} }
    end
  end

  context 'with a zram device removed' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          zram_generator::zram { ['zram0', 'zram1']:
            ensure => absent,
          }
        PUPPET
      end
    end

    describe file('/usr/lib/systemd/zram-generator.conf.d/zram0.conf') do
      it { is_expected.not_to exist }
    end
  end
end
