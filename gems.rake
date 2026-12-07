# frozen_string_literal: true

require_relative 'release_utils'

namespace :gems do
  desc 'Build the gem'
  task :build do
    puts 'TASK START: gems:build'
    sh('rm -f *.gem')
    sh("gem build #{gem_name}.gemspec")
    puts 'TASK END: gems:build'
  end

  desc 'Push (release) the gem to RubyGems'
  idempotent_task :push do
    puts 'TASK START: gems:push'
    sh("gem push #{gem_name}-#{ENV['VERSION']}.gem")
    puts 'TASK END: gems:push'
  end

  desc 'Check that gem credentials have been set'
  task :require_credentials do
    puts 'TASK START: gems:require_credentials'
    path = File.expand_path('~/.gem/credentials')
    unless File.exist? path
      warn('RubyGems credentials are required in `~/.gem/credentials`')
      exit(1)
    end
    unless File.read(path).match?(/^:rubygems_api_key:\s*\S+/)
      warn('`~/.gem/credentials` must contain a line like ' \
           '`:rubygems_api_key: <key>`. If you copied the secret from ' \
           'Secrets Manager, copy only the key string, not the JSON.')
      exit(1)
    end
    unless File.stat(path).mode.nobits?(0o077)
      warn('`~/.gem/credentials` must not be readable by others: ' \
           'chmod 0600 ~/.gem/credentials')
      exit(1)
    end
    puts 'TASK END: gems:require_credentials'
  end
end
