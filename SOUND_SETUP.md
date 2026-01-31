# Emergency Alert Sound Setup

## ⚠️ IMPORTANT: App Works Without Custom Sounds!

The app is **fully functional** without adding custom sound files. It will use the system's default notification/alarm sounds. Custom sounds are **optional** for a more personalized alert experience.

## Sound Files Required (Optional)

To enable custom ringtones for critical alerts, you can add sound files to the project:

### Android Sound Files

Place the following sound files in: `android/app/src/main/res/raw/`

**IMPORTANT**: Only add actual MP3 audio files. Do NOT add text files, readme files, or any non-audio files to this directory as they will cause build errors.

1. **emergency_alert.mp3** - Critical alert sound (loud, urgent alarm)
   - Duration: 6-10 seconds
   - Volume: Maximum
   - Type: Alarm/Siren sound
   - Recommended: Use a loud, attention-grabbing siren or alarm tone

2. **alert_sound.mp3** - High priority alert sound
   - Duration: 3-5 seconds
   - Volume: High
   - Type: Alert beep or notification tone

### iOS Sound Files

Place the following sound files in: `ios/Runner/`

1. **emergency_alert.aiff** - Critical alert sound
   - Format: AIFF (required for iOS)
   - Duration: 6-10 seconds
   - Volume: Maximum

## Sound File Sources

You can:
1. **Create custom sounds** using audio editing software
2. **Download free sounds** from:
   - Freesound.org
   - Zapsplat.com
   - YouTube Audio Library
3. **Use system sounds** (convert from existing alarm tones)

## Recommended Sound Characteristics

For **emergency_alert**:
- Loud, piercing siren
- Continuous alarm pattern
- Impossible to ignore
- Similar to: Emergency broadcast system, tornado siren, air raid siren

For **alert_sound**:
- Clear notification beep
- Attention-grabbing but not alarming
- Similar to: Phone ringtone, doorbell

## Converting Sounds

To convert MP3 to AIFF for iOS:
```bash
ffmpeg -i emergency_alert.mp3 -acodec pcm_s16le emergency_alert.aiff
```

## Testing

After adding sound files:
1. Rebuild the app: `flutter clean && flutter run`
2. Trigger a test alert
3. Ensure sounds play correctly
4. Adjust volume if needed

## Note

- Sound files must be lowercase with no spaces
- Maximum file size: ~1MB recommended
- Supported formats: MP3 (Android), AIFF/CAF (iOS)
