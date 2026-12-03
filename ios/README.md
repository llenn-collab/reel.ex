# reel.ex for iPhone

reel.ex provides on-device Shortcuts actions for iPhone speech transcription:
- **Transcribe Audio (Offline)** accepts an audio file and transcribes speech using Parakeet Ultra.
- **Transcribe Reel (Offline)** accepts the Reel **Audio**, a **Speech Model** selection, and an optional **File Name** (which can be set to the post ID variable or left blank). It queues in the foreground, transcribes audio entirely on-device, and writes the transcript directly to **Files > On My iPhone > reel.ex > ReelDL Transcripts**.

> **Important:** Keep reel.ex open in the foreground until it indicates **Saved**. Once saved, you can share the transcript immediately or access it in the Files app.

## Setup

1. Open `ReelDLSpeech.xcodeproj` in Xcode with the iOS 27 SDK or later. Select a device running iOS 26 or later.
2. Create `ios/Signing.local.xcconfig` with this line. Replace `YOUR_TEAM_ID` with your Apple development team's ID.

   ```xcconfig
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   ```
3. Select the **ReelDLSpeech** scheme and your iPhone in Xcode. Press **⌘R** to install and open the app. In either slot, select a model and tap its download button or **Import from Files**. The download needs an internet connection. For Shruti, import the original shruti.cact file (or its containing folder). For Parakeet or Whisper, import the extracted Core ML model folder for the selected entry. For a fully offline Whisper import, place `config.json`, `tokenizer_config.json`, and `tokenizer.json` from the matching OpenAI model in the Core ML folder. The app downloads any missing tokenizer files during setup.
4. Follow the beginner tap-by-tap [offline shortcut setup](../README.md#optional-offline-on-device-speech-transcription) in the main README.

Parakeet Ultra uses FluidAudio 0.18.3 and its int8 model. WhisperKit 0.9.0 runs the models in the [Argmax Core ML catalog](https://huggingface.co/argmaxinc/whisperkit-coreml/tree/main). Large models require more memory and storage. The blue border marks the active model. When two models are installed, **Make active** selects the model for **App Default**. To change an installed slot’s model, delete it first. Each slot holds a different model.

See the [physical-device release checks](../CONTRIBUTING.md#build-and-verify-the-ios-companion) for the validation required before distribution.

### Preview typography

For Clash Grotesk in local iOS builds, download [Clash Grotesk from Fontshare](https://www.fontshare.com/fonts/clash-grotesk). Copy the Regular, Medium, and Semibold OTF files into `ios/ReelDLSpeech/Fonts/`. Xcode bundles them for offline use. A checkout without the font files uses system typography.


## Shruti CQ4 (Hindi / Hinglish)

Shruti is a 55M-parameter Hindi, English and Hinglish model by [Udgam Labs](https://github.com/udgamlabs/shruti), using Cactus 4.1.0 (Apache-2.0). It adds a 29,546,527-byte model download. The native static engine is linked into the app; it runs entirely offline after installation. No API key, server, Whisper weights or separate iOS app is required.

- **Build requirement:** Xcode 27.2 and iOS 27.2 or later. The upstream iOS and ARM64 simulator Cactus archives are built with that minimum target; the app's deployment target was raised from 26.0 accordingly.
- **Install:** Keep Parakeet Ultra in Model 01. Select Shruti CQ4 in Model 02 and tap Download; alternatively import [shruti.cact](https://huggingface.co/udgamlabs/Shruti/resolve/11f26f7ccdc0324d623937601fe497efceca6e6e/shruti.cact) via Files. The importer checks the exact size and SHA-256.
- **Shortcuts:** Select Hindi / Hinglish in the existing Transcribe Reel (Offline) action. This prefers enabled, installed Shruti over Whisper; App Default still uses the active model, and Parakeet Ultra explicitly uses FluidAudio. Installing a model makes its slot active as before; use Make active on Parakeet to restore it as App Default. The TXT export is unchanged.
- **Offline behavior:** Audio is decoded locally into 16 kHz mono float PCM, Cactus automatically detects Hindi/English and handles its internal long-audio windows. Hindi is generally written in Devanagari, English in Latin script. Output has no guaranteed punctuation/capitalization. Music/noise accuracy is not established.
- **Storage:** The app stores verified weights in Application Support/MediaDLSpeech/Shruti/shruti.cact, excluded from backup. Delete removes the installed file. The runtime has no unload API, so its loaded weights may remain in memory until the app exits.
- **Runtime:** The checked-in vendor layout is ios/Vendor/CactusRuntime.xcframework (arm64 device and arm64 simulator only). To recreate it, run scripts/prepare-shruti-runtime.sh from the repo. The script fetches pinned Cactus release artifacts and verifies them against the release manifest. No Intel simulator slice is available.
- **Local optional weights:** ios/LocalModels/shruti.cact is a convenient local copy for manual import; it is ignored by Git and not embedded in the app. The app can download the model directly instead.

Pinned model SHA-256: b189e954aaed4a9fd41acbad3ac05e486381e96325b22a4c695b9ea5153d7065. The Cactus license and Shruti license/notice are included in ios/Vendor and app resources.
