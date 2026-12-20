# CocoaPods never embeds dynamic frameworks that a pod gets through React Native's
# `spm_dependency`. NitroMediaLiveStream pulls HaishinKit's SRT module that way, and SRT
# links OpenSSL, which ships as a prebuilt dynamic framework. Without this file the app
# builds and then stops at launch with:
#
#   dyld: Library not loaded: @rpath/OpenSSL.framework/OpenSSL
#
# This adds OpenSSL.framework to the frameworks CocoaPods embeds in every app that uses
# NitroMediaLiveStream, so apps need no manual Xcode step. It does nothing when
# something else already embeds OpenSSL.framework, or when React Native embeds Swift
# package frameworks itself (facebook/react-native#58781).
#
# Same approach as rive-nitro-react-native's `ios/rive_spm_embed.rb`.
module NitroMediaLiveStreamSPMEmbed
  POD_NAME = 'NitroMediaLiveStream'
  FRAMEWORK_NAME = 'OpenSSL'
  # Xcode copies a binary target's framework into the shared products directory.
  FRAMEWORK = "${PODS_CONFIGURATION_BUILD_DIR}/#{FRAMEWORK_NAME}.framework"
  EMBEDDED = %r{install_framework "[^"]*/#{FRAMEWORK_NAME}\.framework"|install_spm_framework "#{FRAMEWORK_NAME}"}

  def self.uses_library?(aggregate_target)
    aggregate_target.pod_targets.any? { |pod| pod.pod_name == POD_NAME }
  end

  # facebook/react-native#58781 makes `spm_dependency` embed package frameworks itself,
  # but only into an embed script that already exists.
  def self.react_native_embeds?
    defined?(::SPMManager) &&
      ::SPMManager.instance_method(:dependency).parameters.include?([:key, :embed_frameworks])
  end

  module AggregateTarget
    def framework_paths_by_config
      @nitro_media_live_stream_framework_paths_by_config ||= begin
        paths = super
        if NitroMediaLiveStreamSPMEmbed.uses_library?(self) &&
           !(NitroMediaLiveStreamSPMEmbed.react_native_embeds? && paths.values.any?(&:any?))
          openssl = Pod::Xcode::FrameworkPaths.new(FRAMEWORK)
          paths = paths.transform_values do |list|
            already = list.any? { |path| path.source_path.end_with?("/#{FRAMEWORK_NAME}.framework") }
            already ? list : list + [openssl]
          end
        end
        paths
      end
    end
  end

  module Installer
    def perform_post_install_actions
      super
      aggregate_targets.each do |target|
        next if !NitroMediaLiveStreamSPMEmbed.uses_library?(target) || target.requires_host_target?
        path = target.embed_frameworks_script_path
        next if File.exist?(path) && File.read(path).match?(EMBEDDED)
        Pod::UI.warn "[NitroMediaLiveStream] #{FRAMEWORK_NAME}.framework is not embedded in #{target.name} " \
                     "(expected in #{path}), so the app will stop at launch with dyld " \
                     "\"Library not loaded: @rpath/#{FRAMEWORK_NAME}.framework\". Please report your CocoaPods and " \
                     'react-native versions at https://github.com/Gautham495/react-native-nitro-media-live-stream/issues'
      end
    end
  end
end

unless Pod::AggregateTarget.ancestors.include?(NitroMediaLiveStreamSPMEmbed::AggregateTarget)
  Pod::AggregateTarget.prepend(NitroMediaLiveStreamSPMEmbed::AggregateTarget)
end
unless Pod::Installer.ancestors.include?(NitroMediaLiveStreamSPMEmbed::Installer)
  Pod::Installer.prepend(NitroMediaLiveStreamSPMEmbed::Installer)
end
