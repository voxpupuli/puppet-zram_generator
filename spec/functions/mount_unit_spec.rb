# frozen_string_literal: true

require 'spec_helper'

describe 'zram_generator::mount_unit' do
  # expected values from systemd-escape --path --suffix=mount
  {
    '/run/zram1' => 'run-zram1.mount',
    '/var/my-cache' => 'var-my\x2dcache.mount',
    '/srv//a.b/' => 'srv-a.b.mount',
    '/a/./b' => 'a-b.mount',
    '/.hidden/x' => '\x2ehidden-x.mount',
    '/a b' => 'a\x20b.mount',
    '/a,b' => 'a\x2cb.mount',
    '/über' => '\xc3\xbcber.mount',
    '/' => '-.mount',
  }.each do |path, unit|
    it { is_expected.to run.with_params(path).and_return(unit) }
  end

  it { is_expected.to run.with_params('/a/../b').and_raise_error(ArgumentError, %r{not a normalized path}) }
  it { is_expected.to run.with_params('relative').and_raise_error(ArgumentError) }
end
