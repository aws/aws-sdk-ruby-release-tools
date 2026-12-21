# frozen_string_literal: true

require_relative 'release_utils'

namespace :github do
  desc 'Check for a Github aaccess token'
  task :require_access_token do
    puts 'TASK START: github:require_access_token'
    unless ENV['AWS_SDK_FOR_RUBY_GH_TOKEN']
      warn('A GitHub personal access token with repo and workflow scope is ' \
           "required: export AWS_SDK_FOR_RUBY_GH_TOKEN='<token>'")
      exit(1)
    end
    puts 'TASK END: github:require_access_token'
  end

  desc 'Open a pull request for the release branch'
  task :pull_request do
    puts 'TASK START: github:pull_request'
    require 'octokit'

    gh = Octokit::Client.new(access_token: ENV['AWS_SDK_FOR_RUBY_GH_TOKEN'])
    origin = `git remote get-url origin`
    repo = github_repo_slug(origin)
    unless repo
      warn("Could not determine the GitHub repository from origin: #{origin}")
      exit(1)
    end
    head = "#{repo.split('/').first}:#{release_branch}"
    pull = gh.pull_requests(repo, state: 'open', head: head).first
    pull ||= gh.create_pull_request(
      repo, 'main', release_branch,
      "Release v#{ENV['VERSION']}", changelog_latest
    )
    ensure_release_dir
    File.write(File.join(release_dir, 'pull_request_url'), pull.html_url)
    puts 'TASK END: github:pull_request'
  end

  desc 'Push a new github release'
  idempotent_task :release do
    puts 'TASK START: github:release'
    require 'octokit'

    gh = Octokit::Client.new(access_token: ENV['AWS_SDK_FOR_RUBY_GH_TOKEN'])
    origin = `git remote get-url origin`
    repo = github_repo_slug(origin)
    unless repo
      warn("Could not determine the GitHub repository from origin: #{origin}")
      exit(1)
    end
    out, status = Open3.capture2('git', 'show-ref', "v#{ENV['VERSION']}")
    abort("Tag v#{ENV['VERSION']} not found") unless status.success?
    tag_ref_sha = out.split.first
    tag = gh.tag(repo, tag_ref_sha)
    date = tag.tagger.date.strftime('%Y-%m-%d')
    release = gh.create_release(
      repo, "v#{ENV['VERSION']}",
      name: "Release v#{ENV['VERSION']} - #{date}",
      body: tag.message,
      prerelease: ENV['VERSION'].match('rc') ? true : false
    )

    gh.upload_asset(
      release.url,
      "#{gem_name}-#{ENV['VERSION']}.gem",
      content_type: 'application/octet-stream'
    )
    puts 'TASK END: github:release'
  end
end
