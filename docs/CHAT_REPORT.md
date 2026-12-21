# تقرير جلسة العمل — بناء NBKERNEL لجهاز Redmi Note 10S (rosemary)

- التاريخ: 2026-12-21
- المستودع: <https://github.com/nadjmbo-pixel/NBKERNEL>
- الفرع: `opencode/rosemary-5.10-work`
- الحالة النهائية:
  - البناء في GitHub Actions: **BUILD SUCCESS**
  - فحص الحزمة: **PACKAGE CHECKS PASSED**
  - اختبارات الاستضافة: **PASSED=72 FAILED=0**
  - اختبار الإقلاع على الجهاز: **NOT TESTED**
  - التحقق من العتاد: **NOT TESTED**
  - فلاش أو تعديل الهاتف: **لا**

هذا الملف يوثّق ما تم إنجازه خلال جلسة العمل: المصادر المثبتة، ما تم إضافته وتعديله في المستودع، أوامر البناء، نتائج GitHub Actions، المخرجات والبصمات (SHA-256)، الإخفاقات السابقة وأسبابها، والقيود المتبقية.

---

## 1. الهدف والمتطلبات الأساسية

المطلوب كان العمل على مستودع `nadjmbo-pixel/NBKERNEL`، وتنفيذ البناء والاختبارات والتعبئة داخل خوادم GitHub Actions، لبناء نواة Linux 5.10 حقيقية لجهاز Xiaomi Redmi Note 10S (`rosemary` / MediaTek MT6785) وإنتاج حزمة AnyKernel3 للاستعادة (Recovery ZIP) مع الأدلة والتوثيق.

تم الالتزام بالقيود التالية:

- العمل فقط على الفرع `opencode/rosemary-5.10-work`.
- عدم استخدام force-push أو إعادة كتابة التاريخ أو الدمج في `main`.
- عدم فلاش الهاتف أو إعادة تشغيله أو استخدام fastboot/sideload أو كتابة أي partition.
- عدم إنشاء GitHub Release أو إرسال رسائل Telegram تلقائية.
- عدم استخدام أسرار أو مفاتيح أو PAT.
- عدم اختلاق تعريفات عتاد أو قيم طاقة/جهد أو نتائج اختبارات أو مصادر.
- عدم اعتبار نجاح الترجمة دليلًا على نجاح الإقلاع أو توافق العتاد.

---

## 2. المصادر والإصدارات المثبتة

| العنصر | التثبيت |
|---|---|
| شجرة نواة Linux 5.10 | `Youffx/android_kernel_xiaomi_mt6785_5.10` — الفرع `legacy` — Commit `2c84baa27eb6131c0314d4494f57980c12c0c5e8` |
| إصدار Linux | `5.10.214` |
| إعداد الجهاز | `arch/arm64/configs/rosemary_defconfig` — SHA-256 `7975a623c21d4d7119f26e5e59bc264f66177a98600b642db76e82a851ad6e23` |
| ترخيص النواة | `COPYING` — `GPL-2.0 WITH Linux-syscall-note` — SHA-256 `fb5a425bd3b3cd6071a3a9aff9909a859e7c1158d54d32e07658398cd67eb6a0` |
| قالب AnyKernel3 | `osm0sis/AnyKernel3` — Commit `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` |
| أرشيف AnyKernel3 | SHA-256 `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2` |
| ترخيص AnyKernel3 | `LICENSE` — SHA-256 `df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd` |
| دليل تخطيط أقسام الإقلاع | `LineageOS/android_device_xiaomi_rosemary` — `lineage-24.0` — Commit `5f6de9f809b13816687e946b0ff67b236ba3b5a3` |
| المترجم | Android Clang `r522817` (Clang 18.0.1) مع `LLVM=1 LLVM_IAS=1` على `ubuntu-22.04` |
| SHA-256 لأرشيف Clang | `379100f21159561b5c007c85dfc7acf8f0febf87384463adbd7371300d94491e` |

دليل تخطيط الإقلاع مستخرج من ملفات LineageOS لجهاز `rosemary`:

- `AB_OTA_UPDATER := true`
- `BOARD_USES_RECOVERY_AS_BOOT := true`
- `BOARD_BOOT_HEADER_VERSION := 2`
- `BOARD_INCLUDE_DTB_IN_BOOTIMG := true`
- `BOARD_KERNEL_IMAGE_NAME := Image.gz`
- `BOARD_KERNEL_SEPARATED_DTBO := true`
- `BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864`
- `fstab.mt6785`: `/dev/block/by-name/boot` مع `slotselect`، و`/dev/block/by-name/dtbo` كقسم منفصل، ولا يوجد `vendor_boot` أو `init_boot`.

لم يتم توفير أو فحص نسخة stock HyperOS `boot` image خاصة بالمشرف، لذلك يبقى التوافق مع نسخة ROM/recovery الدقيقة غير مختبر.

---

## 3. ما تم إضافته وتعديله في المستودع

إجمالي التغييرات حتى Commit التوثيق `228d188` مقابل `origin/main` (`236b5e6`): **19 ملفًا، 3175 إضافة، 59 حذفًا**.

### سير العمل (GitHub Actions)

- `.github/workflows/build-5.10.yml`
  - ثلاثة وظائف (Jobs):
    1. `packaging-tests`: اختبارات التعبئة و preflight للمثبّت.
    2. `build-legacy`: بناء Baseline غير المعدّل أولًا، ثم بناء NBKERNEL.
    3. `package-recovery`: تعبئة Recovery ZIP فقط بعد نجاح الوظيفتين السابقتين.
  - يثبّت Commit المصدر ويتحقق من مطابقته لـ gitlink الخاص بـ `kernel/`.
  - يثبّت AnyKernel3 ويتحقق من SHA-256 قبل الاستخراج.
  - لا ينشئ Release، ولا يرسل Telegram، ولا يستخدم أسرارًا، ولا ينفذ أي عملية على الهاتف.
  - يرفع المخرجات كـ Artifacts فقط.

### التعبئة والمثبّت

- `packaging/scripts/fetch-anykernel3.sh` — جلب AnyKernel3 المثبت والتحقق من SHA-256.
- `packaging/scripts/package.py` — بناء الحزمة والتحقق الصارم من:
  - بنية ZIP والمدخلات المسموحة فقط.
  - بصمات ملفات AnyKernel3 المثبتة.
  - أن النواة `Image.gz-dtb` بصيغة gzip وسحر ARM64 صحيح.
  - رؤوس FDT لملفات DTB و totalsize.
  - نصوص العلامة التجارية والإصدار وقواعد Telegram الاختيارية.
  - منع التكرار و path traversal والملفات المحظورة و`.ko` والـ placeholders.
  - توليد `BUILD_INFO.txt` و`SHA256SUMS` وفحص 26 Checksum.
  - ثبات timestamp داخل ZIP.
- `packaging/anykernel/anykernel.sh` — إعداد المثبّت:
  - `device.name1=rosemary` فقط (رفض fail-closed).
  - `BLOCK=/dev/block/by-name/boot`.
  - `IS_SLOT_DEVICE=1` و`SLOT_SELECT=active`.
  - `PATCH_VBMETA_FLAG=0`.
  - `RAMDISK_COMPRESSION=auto`.
  - `do.modules=0`.
  - بدون أي حشوات `dtb`/`dtbo` أو تعديل vbmeta أو wipe.
- `packaging/anykernel/nbk-preflight.sh` — فحوصات ما قبل الكتابة:
  - التحقق من هوية الجهاز `rosemary`.
  - التحقق من وجود مسار قسم `boot`.
  - التحقق من slot (`boot_a` أو `boot_b`).
  - رفض أي تخطيط غير معروف أو غير مدعوم.
  - رفض وجود payloads محظورة.
  - إيقاف العمل قبل أي استدعاء لـ `dump_boot` أو `write_boot` عند فشل أي فحص.
- `packaging/anykernel/README.md` — شرح overlay الخاص بالمثبّت.

### الاختبارات

- `packaging/tests/run_tests.sh` — **72 اختبارًا** تشمل:
  - مسارات النجاح للـ slots `_a` و`_b`.
  - فشل هوية الجهاز (`secret` أو هوية فارغة).
  - فشل غياب القسم أو مسار الإقلاع.
  - فشل تخطيط غير معروف، slot غير صالح، عدم تطابق slot/path.
  - فشل غياب النواة أو payload غير gzip أو وجود `dtbo`.
  - فشل بنية ZIP، غياب `LICENSE`، وجود placeholder، حقن banner.
  - فشل Checksum أو التلاعب بـ `Image`.
  - التحقق من أن جميع حالات الفشل تتوقف قبل أي استدعاء كتابة.
  - اختبار جلب AnyKernel3 المثبت والتحقق من بصمته.
  - التحقق من قواعد `NBKERNEL_TELEGRAM_CHANNEL` (يبقى السطر محذوفًا عند عدم الإعداد، ويرفض القيم غير الصالحة).

### التوثيق والتدقيق

- `packaging/README.md` — دليل التعبئة وإعادة الإنتاج.
- `packaging/BRANDING.md` — العلامة التجارية:
  - `NBKERNEL`
  - `Linux 5.10`
  - `Xiaomi Redmi Note 10S — rosemary`
  - `MediaTek MT6785`
  - `Maintainer: nbnadjm`
  - Telegram اختياري عبر متغير المستودع `NBKERNEL_TELEGRAM_CHANNEL`.
- `docs/FLASHING_AND_RESTORE.md` — دليل النسخ الاحتياطي والتثبيت والاستعادة، والفرق بين AnyKernel3 وMagisk وKernelSU.
- `docs/BUILD_AND_VALIDATION.md` — سجل البناء والتحقق بالأدلة والبصمات.
- `docs/ROSEMARY_COMPATIBILITY.md` — مصفوفة توافق من 24 صفًا بالحالات المسموحة فقط:
  - `present` = 20
  - `not-yet-tested` = 3
  - `missing` = 1
  - `needs-port` = 0
  - `incompatible` = 0
  - `license-blocked` = 0
- `docs/MT6785_REFERENCE_DIFF.md` — مقارنات الملفات المرجعية الثانوية الأربعة ورفض اعتمادها:
  - `mt6785.dts`
  - `mtk_cpufreq_opp_pv_table.h`
  - `mtk_cpufreq_opp_table.h`
  - `mtk_unified_power_data_mt6785.h`
  - لم يتم نسخ أي ملف مرجعي إلى شجرة 5.10.
- `README.md`، `SOURCES.md`، `manifest/sources.json` — تحديث الحالة والمصادر والبصمات.
- `FLASHABLE_ZIP_RUNBOOK.md`، `AGENTS.md`، `OPENCODE_EXECUTION_RUNBOOK.md` — مواصفات وقواعد العمل.

---

## 4. أوامر البناء المنفذة داخل GitHub Actions

بيئة التشغيل: `ubuntu-22.04` مع الحزم:
`bc bison build-essential curl flex git libelf-dev liblz4-tool libncurses-dev libssl-dev lzop python3 rsync unzip zip zlib1g-dev`

### 1) بناء Baseline غير المعدّل

```sh
export LOCALVERSION=
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 rosemary_defconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 -j$(nproc) Image.gz-dtb
```

تم التحقق من:

- `CONFIG_LOCALVERSION="-Genesis"`
- الإصدار `5.10.214-Genesis`
- وجود `Image` و`Image.gz` و`Image.gz-dtb` و`mt6785.dtb` و`rosemary.dtb`.

### 2) إضافة علامة NBKERNEL بعد نجاح Baseline

```sh
export LOCALVERSION=
scripts/config --file out/.config --set-str LOCALVERSION "-NBKERNEL"
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 -j$(nproc) Image.gz-dtb
```

تم التحقق من:

- `CONFIG_LOCALVERSION="-NBKERNEL"`
- الإصدار `5.10.214-NBKERNEL`
- وجود `Linux version 5.10.214-NBKERNEL` داخل `Image`.
- الفرق بين `baseline.config` و`kernel.config` هو سطر واحد فقط خاص بـ `CONFIG_LOCALVERSION`.

### سبب `export LOCALVERSION=`

في المحاولة السابقة أضاف `scripts/setlocalversion` اللاحقة `+` لأن الـ checkout ليس عند tag، فظهر `5.10.214-Genesis+` وفشل فحص الإصدار الصارم. تصدير `LOCALVERSION=` فارغًا لكنه معرّف أوقف إضافة `+`.

---

## 5. سجل محاولات GitHub Actions

| Run ID | Commit | النتيجة | السبب / الملاحظات |
|---|---|---|---|
| `50827354162` | `e699db8` | فشل | وصفة مختلطة GNU binutils/ccache لم تُثبت لبناء Baseline. |
| `50832396284` | `e1a80a8` | فشل قبل التعبئة | تمت العودة إلى `LLVM=1 LLVM_IAS=1` ونجح البناء، لكن فحص الإصدار فشل بسبب `5.10.214-Genesis+`. |
| `50836331748` | `024ff85` | **نجح بالكامل** | بعد `export LOCALVERSION=` نجحت الوظائف الثلاث وتعبئة الحزمة. |

### تفاصيل التشغيل الناجح `50836331748` (Run #4)

- الصفحة: <https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748>
- Commit البناء: `024ff8572851e7a1f475aa17336abc91829db21e`
- وقت البدء: `2026-12-21T15:38:53Z`
- المهام:
  - `packaging-tests`: نجحت في 9 ثوانٍ — **PASSED=72 FAILED=0**
  - `build-legacy`: نجحت في 11 دقيقة و25 ثانية
  - `package-recovery`: نجحت في 9 ثوانٍ — **PACKAGE CHECKS PASSED**
- وقت بناء NBKERNEL: `2026-12-21T15:50:12Z`
- المترجم الفعلي:
  `Android (11967740, +pgo, +bolt, +lto, +mlgo, based on r522817) clang version 18.0.1 (https://android.googlesource.com/toolchain/llvm-project d8003a456d14a3deb8054cdaa529ffbf02d9b262)`
- LLD 18.0.1، GNU Make 4.3، Python 3.10.12.

---

## 6. المخرجات النهائية والبصمات

### النواة والملفات التشخيصية

| الملف | الحجم (بايت) | SHA-256 |
|---|---:|---|
| `Image` | 34,880,000 | `03b1c701d0249a20dfb7e5a46add1967ed720f35939af373a787ced5cacf8442` |
| `Image.gz` | 13,856,562 | `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb` |
| `Image.gz-dtb` | 13,856,562 | `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb` |
| `dtbs/mt6785.dtb` | 169,964 | `ff35bf317754f7b3b83c6a31999cf00f3a02b5477f5646f8d7bf62c2f3824e8e` |
| `dtbs/rosemary.dtb` | 50,448 | `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44` |
| `System.map` | 3,913,095 | `c21f3ef36591a07d79dfad83888627f24178bece56ccb7bcfa2c03a60dd21083` |
| `kernel.config` | 162,109 | `952070304db1f989c711e1cd17c918b867cd8728ee77a2d6a8e7396fc5e46ed4` |

ملاحظة مهمة: `Image.gz-dtb` مطابق تمامًا لـ `Image.gz`، أي أن عدد DTB المضمّنة في النهاية هو **0** (`appended_dtbs=0`)، ويفك ضغط gzip إلى `Image` بحجم 34,880,000 بايت. ملفات `mt6785.dtb` و`rosemary.dtb` المبنية موجودة كملفات تشخيصية منفصلة في الـ Artifact وليست داخل Recovery ZIP.

### حزمة الاستعادة (Recovery ZIP)

- الاسم: `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip`
- الحجم: `16,922,954` بايت
- SHA-256: `bf2c77d84b0d75a27aa8fd2f9c550a3d3c21985be2333cdcd26143dcad69c41d`
- عدد المدخلات: 16
- SHA-256 للنواة داخل الحزمة: `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb`
- تم التحقق من 26 Checksum في `SHA256SUMS` بواسطة `package.py` و`sha256sum -c`، ونجح `unzip -t`.
- الحزمة مبنية من AnyKernel3 المثبت، تحوي `LICENSE` الأصلي، ولا تحوي `dtb` أو `dtbo` أو `.ko` أو vbmeta أو أي payload غير مصرح به.

### Artifacts في GitHub Actions (Run #4)

| Artifact | المحتوى | الحجم لدى GitHub | Digest لدى GitHub |
|---|---|---:|---|
| `NBKERNEL-rosemary-5.10-recovery-4` | `dist/**` (ZIP، `Image`، `Image.gz`، `Image.gz-dtb`، `dtbs/`، الإعدادات، `System.map`، `BUILD_INFO.txt`، `SHA256SUMS`، السجلات) + `package.log` | 57.1 MB | `sha256:8b82e58567e0086ee0545ededa2f7626193f17efbb196356185419406a0adfc0` |
| `NBKERNEL-5.10-build-4` | مخرجات البناء وإعدادات وسجلات Baseline وNBKERNEL وبيانات المترجم والمصدر | 40.9 MB | `sha256:b07105cf03371c33ff87c96597872653e31056e40cb29a931e8463a7eadf8511` |
| `NBKERNEL-5.10-packaging-tests-4` | سجل الاختبارات (`PASSED=72 FAILED=0`) | 1.33 KB | `sha256:30aa9a859370bb60be9f037776827ff33c8664224007d969933331a150fb51a3` |
| `NBKERNEL-5.10-package-log-4` | سجل التعبئة مع `BUILD_INFO.txt` وقائمة الملفات | 2.46 KB | `sha256:939c7ecb90e4a565d62f5f757eb355d2c4be5135af6b8e955c5f4077019cc665` |

تنبيه: بصمات الجدول أعلاه هي بصمات أرشيف الـ Artifact الخارجي من GitHub، وليست بصمة Recovery ZIP الداخلي. مدة الاحتفاظ: 30 يومًا لـ recovery، و14 يومًا لبقية الـ Artifacts.

---

## 7. نتائج التدقيق والقيود المتبقية

### ما أثبتته الاختبارات

- نجاح ترجمة Linux 5.10.214 لجهاز rosemary باستخدام الإعداد المثبت.
- نجاح البناء المرجعي أولًا دون تعديل.
- نجاح تطبيق علامة NBKERNEL دون تغيير الإصدار العلوي.
- نجاح تعبئة ZIP بنمط AnyKernel3 المثبت والتحقق من بنيته وبصماته.
- نجاح 72 اختبارًا للاستضافة، بما فيها حالات الفشل fail-closed قبل أي عملية كتابة.
- أن المثبّت يرفض الأجهزة غير `rosemary`، ويرفض غياب القسم، والتخطيط غير المعروف، والـ slot غير الصالح، والـ payload غير الصالح، والـ dtbo غير المتوقع.
- أن المثبّت يحافظ على ramdisk وDTB الموجود في boot image الأصلي ولا يعدّل vbmeta أو dtbo أو userdata.

### ما لم يتم إثباته / مخاطر يجب الانتباه لها

1. **لم يتم اختبار الإقلاع أو أي عتاد**: الشاشة، اللمس، الكاميرا، الصوت، GPU/Mali، المودم، Wi-Fi/Bluetooth، USB، التخزين، الحساسات، الشحن، البطارية، الحرارة، والإيقاف المؤقت كلها `NOT TESTED`.
2. **لا توجد نسخة stock HyperOS boot image مفحوصة**؛ تخطيط الأقسام مبني على device tree الخاص بـ LineageOS rosemary.
3. **إعداد النواة الفعلي يعطّل عناصر مهمة لـ Android**:
   - `# CONFIG_ANDROID_BINDER_IPC is not set`
   - `# CONFIG_ASHMEM is not set`
   - `# CONFIG_MODULES is not set`

   وهذا خطر كبير على إقلاع Android وتشغيل وحدات vendor، ولم يتم تغييره تلقائيًا في مرحلة البناء هذه.
4. **عدم وجود DTB مضمّن**: لأن `Image.gz-dtb` مطابق لـ `Image.gz`، فإن AnyKernel3 يعيد التعبئة مع الاحتفاظ بـ DTB الموجود في boot image الحالي. توافق النواة الجديدة مع ذلك الـ DTB غير مختبر.
5. **KernelSU غير مدمج**: شجرة 5.10 المثبتة لا تحتوي تكامل KernelSU/ksu، ولم يتم تطبيق باتشات SukiSU الخاصة بـ 4.19. الحزمة ليست وحدة Magisk أو KernelSU.
6. **تدقيق التراخيص الكامل لكل ملفات vendor ما زال معلقًا**؛ لم يتم نسخ blobs أو modules خاصة بالشركة.
7. **لم يتم فلاش أي هاتف** ولم تُجرَ أي عملية fastboot/sideload/reboot-to-bootloader أو كتابة partition.
8. **لم يتم نشر GitHub Release** ولا إرسال Telegram تلقائي.

---

## 8. سجل الـ Commits على الفرع

| Commit | الرسالة |
|---|---|
| `f1a0245` | `feat: add pinned AnyKernel3 recovery packaging and CI validation` |
| `e699db8` | `docs: add packaging, restore, coverage, and reference-diff records` |
| `e1a80a8` | `fix(ci): use verified LLVM toolchain and expose failure diagnostics` |
| `024ff85` | `fix(ci): suppress scm + suffix in kernel release and improve diagnostics` |
| `228d188` | `docs: record successful Actions build, ZIP checksums, and verified config` |

ثم يُضاف Commit هذا التقرير (`docs/CHAT_REPORT.md`) بعده.

---

## 9. روابط مهمة

- المستودع: <https://github.com/nadjmbo-pixel/NBKERNEL>
- الفرع: <https://github.com/nadjmbo-pixel/NBKERNEL/tree/opencode/rosemary-5.10-work>
- سير العمل: <https://github.com/nadjmbo-pixel/NBKERNEL/blob/opencode/rosemary-5.10-work/.github/workflows/build-5.10.yml>
- التشغيل الناجح: <https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748>
- سجل البناء والتحقق: [`docs/BUILD_AND_VALIDATION.md`](BUILD_AND_VALIDATION.md)
- دليل التثبيت والاستعادة: [`docs/FLASHING_AND_RESTORE.md`](FLASHING_AND_RESTORE.md)
- مصفوفة التوافق: [`docs/ROSEMARY_COMPATIBILITY.md`](ROSEMARY_COMPATIBILITY.md)
- فروقات مرجع MT6785 المرفوضة: [`docs/MT6785_REFERENCE_DIFF.md`](MT6785_REFERENCE_DIFF.md)
- دليل التعبئة: [`packaging/README.md`](../packaging/README.md)
- العلامة التجارية: [`packaging/BRANDING.md`](../packaging/BRANDING.md)

لتحميل المخرجات: افتح صفحة التشغيل الناجح ثم قسم **Artifacts** وحمّل `NBKERNEL-rosemary-5.10-recovery-4` (قد يتطلب تسجيل الدخول إلى GitHub). بعد التحميل تحقق دائمًا من `SHA256SUMS` و`BUILD_INFO.txt` قبل أي استخدام مستقبلي.
