//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <audio_output_device_check/audio_output_device_check_plugin.h>

void fl_register_plugins(FlPluginRegistry* registry) {
  g_autoptr(FlPluginRegistrar) audio_output_device_check_registrar =
      fl_plugin_registry_get_registrar_for_plugin(registry, "AudioOutputDeviceCheckPlugin");
  audio_output_device_check_plugin_register_with_registrar(audio_output_device_check_registrar);
}
