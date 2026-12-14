#!/usr/bin/env python3
# Naikkan versi Kotlin Android Gradle plugin ke 2.2.0 (wajib screen_brightness_android).
import re, glob
for f in glob.glob('android/settings.gradle*') + glob.glob('android/build.gradle*'):
    t = open(f).read()
    t2 = re.sub(r'(org\.jetbrains\.kotlin\.android["\' )]+version ["\']?)[0-9][^"\' ]*', r'\g<1>2.2.0', t)
    if t2 != t:
        open(f, 'w').write(t2)
        print('bumped kotlin in', f)
