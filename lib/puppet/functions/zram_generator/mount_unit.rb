# frozen_string_literal: true

# @summary Returns the systemd mount unit name for a path, as `systemd-escape --path --suffix=mount` does.
Puppet::Functions.create_function(:'zram_generator::mount_unit') do
  # @param path Absolute path of the mount point
  # @return The mount unit name
  dispatch :mount_unit do
    param 'Stdlib::Unixpath', :path
    return_type 'String'
  end

  def mount_unit(path)
    parts = path.split('/').reject { |part| part.empty? || part == '.' }
    raise ArgumentError, "zram_generator::mount_unit(): '#{path}' is not a normalized path" if parts.include?('..')
    return '-.mount' if parts.empty?

    escaped = parts.join('/').bytes.each_with_index.map do |byte, i|
      char = byte.chr
      if char == '/'
        '-'
      elsif char.match?(%r{\A[A-Za-z0-9:_]\z}) || (char == '.' && i.positive?)
        char
      else
        format('\\x%02x', byte)
      end
    end
    "#{escaped.join}.mount"
  end
end
