# frozen_string_literal: true

require_relative 'release_utils'

namespace :gems do
  desc 'Build the gem'
  task :build do
    puts 'TASK START: gems:build'
    sh('rm -f *.gem')
    sh('gem', 'build', "#{gem_name}.gemspec")
    puts 'TASK END: gems:build'
  end

  desc 'Push (release) the gem to RubyGems'
  idempotent_task :push do
    puts 'TASK START: gems:push'
    sh('gem', 'push', "#{gem_name}-#{ENV['VERSION']}.gem")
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
    # Match RubyGems' own check (Gem::ConfigFile#check_credentials_permissions)
    # so the release fails here instead of at gem push: exactly 0600, and
    # skipped on Windows, which does not report 0600 as 0600.
    unless Gem.win_platform? || (File.stat(path).mode & 0o777) == 0o600
      warn('`~/.gem/credentials` must have permissions 0600: ' \
           'chmod 0600 ~/.gem/credentials')
      exit(1)
    end
    puts 'TASK END: gems:require_credentials'
  end
end
