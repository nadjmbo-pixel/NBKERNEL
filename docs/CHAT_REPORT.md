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

---

## 10. جولة التوافق مع Android ودمج KernelSU والنسخ الاحتياطي (المرحلة الحالية)

الحالة الحقيقية للإصدار: **COMPILED — NOT DEVICE VALIDATED**. لم يتم فلاش الهاتف ولم تُجرَ أي عملية reboot/fastboot/sideload/partition write من الوكيل أو CI. اختبار الإقلاع والعتاد وAndroid 17 وKernelSU runtime ووحدات vendor والنسخ الاحتياطي/الاستعادة على الهاتف الحقيقي كلها **NOT TESTED**.

### 10.1 عيوب البناء السابق وما تم إصلاحه

1. **إعداد 5.10 كان معطّلًا لعناصر Android الأساسية:** Binder/BinderFS/ashmem/TMPFS/EXT4/fscrypt/fsverity/modules/kprobes/quota/FUSE/overlay/PSI/CGROUP_FREEZER/CGROUP_BPF/netfilter/crypto كانت `n` أو غائبة في الإعداد الفعلي السابق. تمت إضافة `packaging/configs/rosemary-android.config` (101 تعيين `CONFIG_...` مفعّل + تعطيل صريح واحد `# CONFIG_MTK_SCP is not set`؛ 102 مدخل رمز إجمالًا، وكل رمز موجود في شجرة Kconfig المثبتة) ودمجه بعد البناء المرجعي النظيف ثم `olddefconfig` ثم التحقق البرمجي من الإعداد الفعلي.
2. **KernelSU لم يكن مدمجًا:** شجرة 5.10 المثبتة لا تحتوي KernelSU. تمت إضافة سكربتات fetch/integrate الرسمية المثبتة على `tiann/KernelSU` tag `v3.3.2` commit `fdd2012b811825045f757d6dc502707558f140f7` مع كامل التاريخ (2767 commit → إصدار 32767)، والتحقق من tarball وتراخيص الملفات، وتطبيق خطافات `setup.sh` بشكل idempotent، وتفعيل preinit عبر `HEADERS_INSTALL=y`، والتحقق من ظهور سطور البناء والرموز والسلاسل في `Image` و`System.map`.
3. **لا نسخ احتياطي قابل للاستعادة في المثبّت:** كان المثبّت يذكر صراحة أنه لا ينسخ boot احتياطيًا. تمت إضافة `nbk-backup.sh`: يختار/يتحقق من مجلد دائم قابل للكتابة قبل `dump_boot`، ينسخ `$BOOTIMG` بعد `dump_boot` وقبل `write_boot`، يتحقق من الحجم وSHA-256 ويكتب `.img` و`.sha256` و`.txt`، ويتوقف fail-closed قبل أي كتابة عند أي فشل.
4. **تحليل boot/DTB/DTBO ناقص سابقًا:** تم تحليل ملفات ROM التي وفرها المالك محليًا دون إضافتها للمستودع، وتبيّن أن `boot.img` المزوّد هو W4xOne TWRP/hybrid recovery-as-boot وليس بالضرورة stock HyperOS نظيفًا؛ وتم توثيق ذلك في `docs/BOOT_IMAGE_ANALYSIS.md` و`docs/DEVICE_TREE_AUDIT.md`.
5. **تعارض تصدير الرموز عند تفعيل MODVERSIONS:** فشل ربط `vmlinux.o` في التشغيل `50868711356` بسبب رموز `__crc_*` مكررة من `EXPORT_SYMBOL` ضعيف/حقيقي لنفس الرموز (`register_3way_semaphore_notifier`، `unregister_3way_semaphore_notifier`، `dmabuf_to_secure_handle`، `clk_buf_voter_ctrl_by_id`، و`scp_ipi_send`). تمت إضافة رقعة مراجَعة `packaging/patches/0001-mtk-weak-stub-export-guards.patch` لحماية الـ stubs الضعيفة في `mtk_stubs.c` عندما تكون التعريفات الحقيقية مبنية، وتعطيل `CONFIG_MTK_SCP` الرئيسي غير المدعوم لـ MT6785 مع الإبقاء على `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y` القديم؛ وأضيف تحقق في `validate-config` واختبارات host للرقعة والإعداد.
6. **الاختبارات والتوثيق:** أضيفت اختبارات host للنسخ الاحتياطي والإعداد وKernelSU وboot v2/DTBO/FDT ورقعة الرموز (المجموع 87 اختبارًا)، وأضيفت كل ملفات §13 المطلوبة وحدّثت README/SOURCES/manifest.

### 10.2 إعدادات Android التي تغيرت وسببها

- **IPC/ذاكرة مشتركة:** `ANDROID_BINDER_IPC=y`, `ANDROID_BINDERFS=y`, `ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`, `ASHMEM=y`, `TMPFS=y` — مطابقة لإعداد stock 4.19 وramdisk/vintf المزوّد.
- **ملفات/تشفير/تحقق:** EXT4 (+ext2/ACL/security)، FS_ENCRYPTION + INLINE_CRYPT (5.10 لا يحتوي رموز `EXT4_FS_ENCRYPTION`/`F2FS_FS_ENCRYPTION`/`F2FS_FS_VERITY`)، FS_VERITY + BUILTIN_SIGNATURES، FUSE_FS، OVERLAY_FS، QUOTA/QFMT_V2/TREE/NETLINK — مبنية على fstab.mt6785 واستخدام Android للـ metadata/data وdm-verity.
- **أقسام ديناميكية/verity:** MD، BLK_DEV_DM، DM_VERITY/FEC، DM_CRYPT، DM_DEFAULT_KEY، DM_SNAPSHOT، DM_UEVENT — مطابقة لـ super/logical partitions وverified boot في المصدر.
- **وحدات/kprobes/رموز:** MODULES، MODULE_UNLOAD، MODVERSIONS، MODULE_SRCVERSION_ALL، KPROBES، KPROBE_EVENTS، KALLSYMS_ALL + DEBUG_KERNEL، HEADERS_INSTALL — مطلوبة لـ KernelSU (`KSU` يعتمد على `KPROBES && EXT4_FS`) ومطابقة لـ stock 4.19؛ `HEADERS_INSTALL` يجعل Kbuild يبني preinit runner.
- **عمليات/شبكة/تشفير:** PSI، CGROUP_FREEZER، CGROUP_BPF، PM_WAKELOCKS (limit 100/GC)، UNIX/PACKET/BRIDGE/XFRM/ESP/NET_KEY/VETH/TUN/NET_SCHED/NET_CLS_ACT، NF_CONNTRACK/NETFILTER_XTABLES/NF_NAT/IP(v4/v6) tables + common XT matches، AES/XTS/CTS/CBC/ECB/CTR/HMAC/SHA512 + ARM64 AES CE، BLK_DEV_LOOP، ودوال USB gadget الموجودة في stock.
- **KernelSU:** `CONFIG_KSU=y`، مع `KSU_DEBUG`/`KSU_DISABLE_MANAGER`/`KSU_DISABLE_POLICY` غير مفعّلة (default n)، ومدير الحزمة الافتراضي `me.weishu.kernelsu`.
- **تعارضات MTK مع MODVERSIONS:** `CONFIG_MTK_SCP` معطّل صراحة (`# CONFIG_MTK_SCP is not set`) لأن درايفر remoteproc الرئيسي يدعم mt8183/mt8192 فقط ويتعارض `scp_ipi_send` الضعيف مع `scp_wrapper_ipi.c` القديم؛ ويسقط معه تلقائيًا `CONFIG_RPMSG_MTK_SCP` و`CONFIG_VIDEO_MEDIATEK_VCODEC_SCP`. تُطبَّق رقعة `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (SHA-256 `02d9cf0d5acbec2cdda442b1a59c85bc65fcea45742f9375f3c2799f1a30a1ca`) بعد البناء المرجعي وتحمي `register_3way_semaphore_notifier`/`unregister_3way_semaphore_notifier` (عند تعطيل SND_SOC_MEDIATEK)، `dmabuf_to_secure_handle` (عند تعطيل MTK_TRUSTED_MEMORY_SUBSYSTEM)، و`clk_buf_voter_ctrl_by_id` (عند تعطيل MTK_CLKBUF أو MTK_CLKBUF_V1). محاكاة kconfiglib محليًا أظهرت تغيّر 3 رموز فقط (`MTK_SCP`، `RPMSG_MTK_SCP`، `VIDEO_MEDIATEK_VCODEC_SCP`) وبقاء كل الرموز المطلوبة `=y` (84) دون أي `=m` جديد.
- **متروك عن قصد:** `CPU_IDLE=n` لأن stock استخدم `ARM_MTK_CPUIDLE` غير الموجود في 5.10، وربط MTK LPM/PSCI idle غير مختبر؛ كما بقيت `DEVTMPFS`/`SECURITYFS`/`SECURITY_PATH`/`NF_TABLES`/`MODULE_SIG` مثل stock، واحتُفظ بإضافات baseline مثل USER_NS/CGROUP_DEVICE/CGROUP_PIDS/IPC_NS.

### 10.3 دمج KernelSU وأدلة التحقق

- المصدر الرسمي فقط: `https://github.com/tiann/KernelSU`، tag `v3.3.2`، commit `fdd2012b811825045f757d6dc502707558f140f7`، عدد commits 2767 → نسخة `32767`.
- SHA-256 المثبتة: tarball `c0353b8e77ac24b80dc8cc6ef2c6f3210b3b753d25dd54a769ffd27650578a05`؛ `LICENSE` `3972dc97...`؛ `kernel/LICENSE` (GPL-3.0) `8177f975...`؛ Kconfig/Kbuild/setup.sh/Makefile موثقة في `docs/KERNELSU_INTEGRATION.md` و`SOURCES.md`.
- الدمج عبر `fetch-kernelsu.sh` (استنساخ بتاريخ كامل + تحقق tag/commit/hashes/tarball) ثم `integrate-kernelsu.py` الذي يتحقق من hashes ملفات `drivers/Makefile` و`drivers/Kconfig` الأصلية، ينشئ symlink `drivers/kernelsu` إلى `KernelSU/kernel`، يضيف سطر `obj-$(CONFIG_KSU) += kernelsu/` وسطر `source "drivers/kernelsu/Kconfig"`، ويعاد تشغيله بـ `--check-only` لإثبات idempotence.
- أدلة CI: وجود `-- KernelSU version: 32767` و`-- KernelSU: Git repo detected at` و`-- KernelSU Manager package name: me.weishu.kernelsu`، غياب تحذير `KSU_GIT_VERSION not defined` و`preinit disabled`، وجود `out/usr/include/linux/unistd.h` و`out/drivers/kernelsu/preinit/runner.elf`، رموز `kernelsu_init*`/`ksu_*` في `System.map`، وسلاسل `welcome to KernelSU version` و`me.weishu.kernelsu` في `Image`، وتسجيل كل ذلك في `kernelsu-build-evidence.txt` و`BUILD_INFO.txt`.

### 10.4 مصادر DTB/DTBO وتحليل boot image

- ROM المطابق المزوّد: `HyperOS_Rosemary_OS4.0.8.XBNMIXM.D02_hybrid_Recovery.zip` (تحليل محلي فقط، لا توجد blobs في المستودع).
- `boot.img` (67,108,864 بايت، SHA-256 `db3bae0657adb85edabf517e77ed586b3839d889ee45997260ab9bc9d288c65f`): boot header v2، page 2048، header_size 1660، cmdline `bootopt=64S3,32N2,64N2 buildvariant=userdebug`؛ لكنه W4xOne TWRP/hybrid recovery-as-boot (`4.19.325-hyperkernel_01820261209`)، وليس إثباتًا لنسخة stock نظيفة.
- قسم kernel: gzip يفك إلى ARM64 Image + FDT[0] أساسي (168,385 بايت، SHA-256 `14927626...`) + FDT[1] overlay (50,448 بايت، SHA-256 `278566f9...`). قسم dtb في الهيدر (168,449 بايت) هو جدول DTBO big-endian يحتوي FDT[0].
- `dtbo.img` (8,388,608 بايت، SHA-256 `557087d0...`): جدول DTBO يحتوي FDT بحجم 50,448 وبصمة `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44` — مطابق تمامًا لـ `rosemary.dtb` المبني من 5.10.
- `mt6785.dtb` المبني من 5.10 (169,964 بايت، SHA-256 `ff35bf31...`) يختلف عن FDT[0] في stock boot؛ و5.10 لا يحتوي رموز Kconfig `BUILD_ARM64_APPENDED_DTB_IMAGE`، لذلك `Image.gz-dtb` المبني لا يحتوي DTBs مضافة (مطابق لـ `Image.gz`). المثبّت يحافظ على ramdisk وقسم dtb الموجود في boot ولا يرسل أي payload لـ dtbo/vbmeta/DLKM. مسار اختيار DTB على العتاد غير مثبت و**NOT TESTED**.
- تحليل بنيوي آلي: `package.py validate-boot` يتحقق من boot v2/DTBO/FDT/kernel gzip؛ اختبارات host تغطي حالات ناجحة وفاشلة، وCI يبني fixture boot v2+DTBO من `rosemary.dtb` وpayload الحقيقيين ويتحقق منه هيكليًا فقط.

### 10.5 حالة تعريفات كل مكوّن عتادي

التعريفات الموجودة في شجرة 5.10 المحفوظة (MTK platform mt6785، display/touch/camera/audio/GPU/modem/connectivity/USB/UFS/battery/thermal/sensors) لم تُحذف. الحالة الواقعية لكل مكوّن (شاشة، لمس، كاميرا، صوت، GPU/Mali، مودم، Wi-Fi/BT، USB، تخزين، حساسات، شحن، بطارية، حرارة، suspend/CPU idle) هي **NOT TESTED** على الهاتف. وحدات vendor في `/vendor/lib/modules` المأخوذة من صورة vendor EROFS لها vermagic `4.19.191-perf-g83a4fd2b1ed4`؛ تفعيل MODULES/MODVERSIONS لا يجعلها متوافقة ABI مع 5.10، وتحميلها **NOT TESTED** وغير مفترض. التفاصيل في `docs/HARDWARE_SUPPORT.md`.

### 10.6 الاختبارات PASS وFAIL وNOT TESTED

- **PASS (host/CI):** 87 اختبار host (منها fail-closed للأجهزة/الـ slots/التخطيط/الـ payload، ترتيب النسخ الاحتياطي بعد dump_boot وقبل write_boot، فشل النسخ الاحتياطي قبل الكتابة، تحقق الإعداد الفعلي ورفض `CONFIG_MTK_SCP`، فحص حراس رقعة `mtk_stubs.c`، تحقق مصدر KernelSU ورفض commit غير مثبت، رفض شجرة kernel غير مطابقة، تحليل boot v2/DTBO/FDT، ZIP/checksum/tamper)؛ بناء baseline `5.10.214-Genesis` ثم تطبيق الرقعة ودمج KernelSU والإعداد الجديد وبناء `5.10.214-NBKERNEL`؛ تحقق الإعداد الفعلي والرموز والـ DTB/DTBO/image وZIP (تُسجَّل النتيجة النهائية أدناه بعد اكتمال التشغيل الحالي).
- **FAIL:** لا يوجد فشل متبقٍ في آخر تشغيل ناجح (النتيجة النهائية تُحدَّث في §10.11 بعد اكتمال التشغيل الحالي `50876801763` على commit `bf84441`؛ التشغيل السابق `50868711356` فشل في ربط `vmlinux.o` بسبب تكرار `__crc_*` وتم إصلاح سببه).
- **NOT TESTED:** الإقلاع الفعلي، Android 17 userspace/Binder/ashmem/F2FS/fscrypt/dm-verity، كل العتاد، KernelSU manager/root runtime، تحميل وحدات vendor 4.19، إعادة التعبئة الفعلية بـ magiskboot على الهاتف، والنسخ الاحتياطي/الاستعادة الحقيقيين.

### 10.7 معلومات ما زالت مطلوبة من المالك

- صورة stock boot نظيفة ومطابقة تمامًا لإصدار ROM/الـ slot إن أراد يقين rollback أكبر (المزوّد حاليًا TWRP/hybrid).
- نتيجة اختبار إقلاع حقيقية مع سجل `dmesg`/`logcat` إن نجح أو إشارة فشل إن لم يقلع.
- اختبار مدير KernelSU الرسمي المناسب v3.3.2 يدويًا على الهاتف (التطبيق غير مرفق في ZIP).
- أي سجلات عن فشل العتاد/الوحدات/الصوت/الكاميرا/Wi-Fi لتوجيه الإصلاحات اللاحقة.
- موافقة صريحة قبل أي محاولة تفليش/اختبار على الهاتف؛ الوكيل لا يفلش الهاتف.

### 10.8 Commits والتشغيل الحالي

- الفرع: `opencode/rosemary-5.10-work` (بدون force-push أو دمج إلى main).
- commit التنفيذ الرئيسي: `2ae3b96` (`feat: integrate KernelSU, Android config, boot backup and CI validation`).
- commits لاحقة: `a4d235b` (كل الوثائق وSOURCES/manifest)، `eea7d66` (تفعيل NETDEVICES/NET_CORE/ARM64_CRYPTO)، `b01f45f` (تشخيصات CI مدمجة عبر annotations)، `bf84441` (إصلاح تعارضات `__crc_*` عبر رقعة `mtk_stubs.c` وتعطيل `CONFIG_MTK_SCP`، اختبارات 87).
- commit التوثيق النهائي/تحديث النتائج: يُسجَّل بعد دفعه (تعديلات docs فقط بعد اكتمال التشغيل، لا تعيد تشغيل CI لأن مسارات docs غير مشمولة في triggers).
- تشغيل CI الحالي: `50876801763` — <https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50876801763> على commit `bf84441` (النتائج النهائية والـ artifacts في §10.11 بعد اكتماله).

### 10.9 النسخ الاحتياطي والاستعادة

المثبّت يختار مجلد نسخ احتياطي دائم قابل للكتابة قبل `dump_boot` (مجلد الـ ZIP الدائم أو `/sdcard/NBKERNEL/backup` أو `/data/media/0/NBKERNEL/backup`؛ وإذا لم يتوفر يتوقف قبل أي كتابة). بعد `dump_boot` ينسخ `boot_a/boot_b-<UTC>-<pid>.img` ويتحقق من الحجم وSHA-256 ويكتب `.sha256` و`.txt`، ثم فقط يكتب الـ boot عبر AnyKernel3. الاستعادة تتم يدويًا من recovery/fastboot بكتابة الصورة الخام المتحقق منها إلى نفس partition للـ slot النشط فقط (`boot_a` أو `boot_b`)، بعد التحقق من checksum، مع عدم لمس dtbo/vbmeta/userdata. الخطوات والأوامر التحذيرية في `docs/BACKUP_AND_RESTORE.md`، والتجربة الحقيقية **NOT TESTED**.

### 10.10 حالة الإصدار الحقيقية

**COMPILED — NOT DEVICE VALIDATED**: نجاح CI يعني فقط أن البناء والتحقق الهيكلي/الاستضافة/الحزمة ناجحة. لا يوجد دليل إقلاع أو عتاد أو KernelSU runtime على هاتف rosemary، لذلك لا يجوز تسمية ZIP "READY TO FLASH" ولا إنشاء Release تلقائي.

### 10.11 نتائج التشغيل النهائي (تُملأ بعد اكتمال CI)

{{FINAL_CI_RESULTS}}
