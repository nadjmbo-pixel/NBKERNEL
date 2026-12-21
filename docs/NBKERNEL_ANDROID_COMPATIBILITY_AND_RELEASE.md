# NBKERNEL — Android Compatibility & Final Release Requirements
## تعليمات إلزامية لـ OpenCode

**Repository:** https://github.com/nadjmbo-pixel/NBKERNEL  
**Target:** Xiaomi Redmi Note 10S — `rosemary` — Model `M2101K7BNY`  
**SoC:** MediaTek MT6785  
**Target kernel:** Linux 5.10.214  
**Working branch:** `opencode/rosemary-5.10-work`

> الهدف هو إنتاج Kernel متوافق فعليًا مع هاتف rosemary، وليس مجرد نجاح compilation أو إنشاء ZIP. لا تعتبر أي حزمة جاهزة للتفليش دون إثبات التوافق. لا تفلّش الهاتف ولا تنفذ أي كتابة إلى أقسامه.

---

## 1. المهمة الأساسية

راجع المستودع والبناء السابق كاملًا، ثم أصلح كل ما يمنع تشغيل NBKERNEL على Redmi Note 10S. حافظ على اسم NBKERNEL والهوية والميزات والملفات والاختبارات الحالية. لا تحذف ميزة أو تعريفًا لتسهيل البناء؛ أي تغيير ضروري يجب تبريره وتوثيقه.

نفّذ العمل على الفرع الحالي أو فرع عمل منفصل آمن، مع commits صغيرة وواضحة، ثم شغّل GitHub Actions وارفع تقارير ومخرجات البناء.

## 2. معلومات البناء المرجعية — تحقق منها قبل الاعتماد

- Kernel source: https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10
- Branch: `legacy`
- Pinned source commit: `2c84baa27eb6131c0314d4494f57980c12c0c5e8`
- Device tree reference: https://github.com/LineageOS/android_device_xiaomi_rosemary
- Device tree branch/commit: `lineage-24.0` / `5f6de9f809b13816687e946b0ff67b236ba3b5a3`
- AnyKernel3 commit: `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`
- Compiler reference: Android Clang r522817 / Clang 18.0.1
- Build environment: Ubuntu 22.04
- Defconfig: `rosemary_defconfig`
- Previous successful build commit: `024ff8572851e7a1f475aa17336abc91829db21e`
- Previous CI run: https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748

البناء السابق أنتج ZIP بحجم 16,922,954 bytes وبصمة SHA256:
`bf2c77d84b0d75a27aa8fd2f9c550a3d3c21985be2333cdcd26143dcad69c41d`

هذه بيانات تاريخية فقط وليست موافقة على تثبيت تلك الحزمة.

## 3. عيوب حرجة معروفة يجب إصلاحها

التقرير السابق وثّق هذه النواقص:

1. `CONFIG_ANDROID_BINDER_IPC` غير مفعّل.
2. `CONFIG_ASHMEM` غير مفعّل؛ تحقق هل يحتاج النظام ashmem القديم أو memfd أو كليهما.
3. `CONFIG_MODULES` غير مفعّل؛ يجب التحقق من تحميل وحدات vendor وتوافقها.
4. KernelSU غير مدمج في البناء السابق.
5. ملف `Image.gz-dtb` كان مطابقًا لـ `Image.gz`، أي لم يتم إلحاق DTB (`appended_dtbs=0`).
6. لا توجد نسخة stock HyperOS boot image موثقة ومفحوصة.
7. لا يوجد اختبار إقلاع أو اختبار عتاد فعلي.
8. لم يتم إثبات توافق ZIP مع تخطيط أقسام الهاتف الفعلي.

ابدأ بتأكيد كل نقطة من ملفات المشروع ونتائج CI؛ لا تفترض أن الوضع لم يتغير.

## 4. Android kernel configuration

دقّق `rosemary_defconfig` وكل fragments/configs المستخدمة. أصلح وأثبت التوافق الفعلي مع:

- Android Binder IPC وBinder filesystem/devices.
- Shared memory: ashmem و/أو memfd وفق متطلبات Android الفعلية.
- Kernel modules، module loading/unloading، symbol versioning، `CONFIG_MODVERSIONS` والتوقيع عند الحاجة.
- SELinux وsecurity framework.
- Device mapper وdm-verity وفق تخطيط النظام.
- ext4 وF2FS وأنظمة الملفات المستخدمة.
- Encryption وfscrypt عند الحاجة.
- Cgroups وnamespaces.
- ZRAM وswap وmemory management وlow-memory handling.
- CPU frequency scaling وCPU idle وscheduler.
- Networking وUSB gadget.
- Thermal framework وpower management.
- واجهات Android/vendor المطلوبة.

لا تفعّل رموزًا عشوائيًا. افحص وجود التنفيذ واعتمادياته، وقارن مع kernel/device environment الأصلي. لا تدّعِ vendor module compatibility دون فحص الوحدات الفعلية وإصداراتها وsymbols المطلوبة.

## 5. KernelSU

ادمج KernelSU بطريقة رسمية ومتوافقة مع kernel 5.10:

- راجع توثيق ومصدر KernelSU الرسميين وحدد طريقة الدمج المناسبة لهذا الفرع.
- ثبّت commit/tag محددًا وسجّل المصدر والترخيص.
- طبّق patches وbuild hooks المطلوبة فقط بعد مراجعتها.
- تحقق من config والرموز والملفات الناتجة وسجلات البناء.
- تحقق من عدم تعارض الدمج مع Android أو وحدات vendor أو آلية root الموجودة.
- وثّق طريقة تحقق المالك من KernelSU بعد إقلاع الهاتف.

لا تستبدل KernelSU بحل آخر، ولا تدّعِ دعمه لمجرد أن الهاتف يحتوي حاليًا على KernelSU.

## 6. DTB / DTBO / Boot image — لا تخمّن

حلّل boot image أصليًا من نفس الهاتف أو firmware مطابقًا تمامًا. اطلب من المالك الملفات أو المعلومات الناقصة بدل التخمين.

تحقق من:
- نوع kernel image الصحيح وطريقة تحميله.
- DTB وDTBO: منفصلان أم مدمجان، ومصدرهما الصحيح.
- boot image header version، page size، offsets، cmdline والبيانات الوصفية.
- وجود vendor_boot وأي أقسام مرتبطة.
- تخطيط الأقسام الفعلي وأسماء partitions.
- توافق AnyKernel3 مع هذا التخطيط.
- توافق boot/recovery method مع جهاز المالك.

قارن boot image الأصلي مع مخرجات البناء. لا تستخدم DTB لجهاز آخر ولا تفترض أن device tree من LineageOS يطابق HyperOS دون تدقيق. إذا تعذر إثبات التخطيط، أوقف اعتماد ZIP كتثبيت جاهز.

## 7. تدقيق العتاد والتعريفات

راجع المصادر والتكوينات الخاصة بكل مكوّن، ولا تحذف driver قائمًا دون مبرر:

- Display/panel وtouchscreen.
- Mali GPU وتعريفاته وواجهات userspace.
- Camera sensors/interfaces.
- Audio/speaker/microphone.
- Modem/cellular/data.
- Wi-Fi وBluetooth.
- USB.
- Internal storage وext4/F2FS.
- Sensors.
- Charging وbattery reporting.
- Thermal sensors/throttling.
- Suspend/resume وwake sources.
- CPU/power management.

أنشئ `docs/HARDWARE_SUPPORT.md` بجدول لكل مكوّن: المصدر، config، driver، طريقة التحقق، الحالة (PASS/FAIL/NOT TESTED).

## 8. الأداء والاستقرار

بعد إصلاح التوافق، راجع CPU scheduler/frequencies، memory management، ZRAM، I/O scheduler، storage، GPU، thermal، idle power واستهلاك البطارية.

الأولوية: الاستقرار، التوافق، السلامة الحرارية، البطارية، السلاسة، ثم الأداء. لا تعطّل thermal protections أو battery protections. لا تضف overclock/undervolt أو تغييرات خطرة دون دليل خاص بالجهاز واختبار آمن. لا تعد بتحسين FPS أو البطارية دون قياس.

## 9. Recovery ZIP وسلامة المثبّت

أنشئ ZIP خاصًا بـ rosemary فقط بعد التحقق من boot layout. يجب أن:

- يتحقق من codename/device identity ويرفض أي جهاز آخر.
- يتحقق من التخطيط والـ slot إن كان ينطبق.
- يحدد هدف الكتابة بطريقة مثبتة، ولا يخمّن partition.
- يرفض التخطيطات غير المعروفة أو غير المدعومة.
- يتعامل مع DTB/DTBO وفق التخطيط المثبت.
- يحافظ على backup قابل للاستعادة قبل أي استبدال.
- لا يمسح بيانات المستخدم ولا يكتب إلى أقسام غير مطلوبة.
- لا ينفذ firmware flashing أو bootloader changes.
- يفشل بأمان ويعرض سببًا واضحًا عند أي تحقق غير ناجح.

لا تسمِّ ZIP بأنه READY TO FLASH إذا كانت معلومات boot layout غير مكتملة. اختبر منطق المثبّت على host/test fixtures دون تنفيذ أي كتابة على هاتف حقيقي.

## 10. النسخ الاحتياطي والاستعادة

أنشئ `docs/BACKUP_AND_RESTORE.md` و`docs/FLASHING_GUIDE.md` مع خطوات واضحة للتحقق من الجهاز والـ slot، حفظ boot الأصلي وDTB/DTBO والأقسام ذات الصلة، حساب SHA256، واستعادة النسخة الأصلية عند bootloop.

لا تفترض وجود bootloader unlocked أو recovery معين. اذكر المتطلبات والمخاطر بدقة. لا تنفذ أي flash أو reboot أو partition write بنفسك.

## 11. CI والاختبارات

حافظ على GitHub Actions الحالي وطوّره ليقوم بـ:

1. تثبيت مصادر وأدوات البناء بإصدارات/commits محددة.
2. تسجيل compiler version وenvironment.
3. بناء baseline عند الحاجة ثم NBKERNEL.
4. فحص kernel version وconfig الفعلي.
5. التحقق من Binder/shared memory/modules/KernelSU.
6. التحقق من DTB/DTBO والـ image layout.
7. فحص ZIP وinstaller logic وdevice rejection.
8. فحص checksums ورفع logs/artifacts.
9. إظهار PASS/FAIL/NOT TESTED لكل اختبار.

لا تعتبر وجود ملف دليلًا على صحة محتواه. يجب فحص المحتوى والنتيجة. احتفظ بالاختبارات الـ72 السابقة وأضف اختبارات للتوافق الجديد؛ لا تخفِ الاختبارات الفاشلة.

## 12. مراحل التحقق

**A — Static audit:** source، config، DTB/DTBO، boot image، compiler، image format.

**B — Host tests:** build، ZIP integrity، checksums، installer safety، wrong-device rejection، unknown-layout rejection، backup/restore logic، config validation.

**C — Device tests:** لا تتم إلا بمشاركة المالك وبموافقته. تشمل boot، Android startup، KernelSU، display/touch، modem، Wi-Fi، Bluetooth، camera، audio، storage، sensors، charging، battery، thermal، suspend/resume وإعادة التشغيل.

كل اختبار لم ينفذ على الجهاز يوسم `NOT TESTED`. لا تختلق نتائج.

**D — Release gate:** لا تعلن READY TO FLASH إلا بعد نجاح الفحوصات الثابتة، إثبات boot layout، وتوفر أدلة تحقق فعلية كافية. دون اختبار هاتف حقيقي، الحالة هي `COMPILED — NOT DEVICE VALIDATED`.

## 13. ملفات التوثيق المطلوبة

أنشئ أو حدّث دون حذف السجلات السابقة:

- `README.md`
- `docs/CHAT_REPORT.md`
- `docs/ANDROID_COMPATIBILITY.md`
- `docs/DEVICE_TREE_AUDIT.md`
- `docs/KERNELSU_INTEGRATION.md`
- `docs/HARDWARE_SUPPORT.md`
- `docs/BOOT_IMAGE_ANALYSIS.md`
- `docs/BUILD_VALIDATION.md`
- `docs/BACKUP_AND_RESTORE.md`
- `docs/FLASHING_GUIDE.md`
- `docs/RELEASE_CHECKLIST.md`
- `docs/KNOWN_ISSUES.md`
- `docs/SOURCES.md`
- `docs/CHANGELOG.md`

وثّق لكل مصدر خارجي repository وbranch وcommit وlicense والملفات المستوردة والتعديلات. حافظ على copyright notices ولا تدمج ملفات proprietary من مصادر مجهولة.

## 14. Git والعمل الآمن

- افحص حالة المستودع والفرع والملفات والـ workflows قبل التعديل.
- اعمل على branch آمن ولا تستخدم force-push.
- لا تمسح أو تعِد كتابة التاريخ أو تقارير البناء السابقة.
- استخدم commits صغيرة ورسائل واضحة.
- لا تدمج إلى main تلقائيًا.
- لا تفلّش الهاتف ولا تنفذ reboot أو fastboot أو sideload أو أي partition write.
- لا تغيّر إعدادات الهاتف.

## 15. التقرير النهائي المطلوب

قدّم تقريرًا عربيًا واضحًا يذكر:
1. كل عيوب البناء السابق وما تم إصلاحه.
2. إعدادات Android التي تغيرت وسبب كل تغيير.
3. طريقة دمج KernelSU وأدلة التحقق.
4. مصادر DTB/DTBO وتحليل boot image.
5. حالة تعريفات كل مكوّن عتادي.
6. الاختبارات PASS وFAIL وNOT TESTED.
7. أي معلومات ما زالت مطلوبة من المالك.
8. source commits وCI run الناجح.
9. اسم ZIP وحجمه وSHA256 ورابط artifact.
10. طريقة النسخ الاحتياطي والاستعادة.
11. حالة الإصدار الحقيقية: compiled فقط، device-tested، أو ready for installation مع الأدلة.

## 16. شروط قبول العمل

- [ ] هوية rosemary مؤكدة.
- [ ] Linux 5.10 source مثبت ومحدد.
- [ ] Binder متوافق.
- [ ] Shared memory متوافق.
- [ ] Kernel modules ودعم vendor modules مدققان.
- [ ] KernelSU مدمج ومتحقق منه.
- [ ] DTB/DTBO صحيحان.
- [ ] boot image layout مثبت من مصدر مطابق.
- [ ] Android filesystems/interfaces المطلوبة متحققة.
- [ ] العتاد مدقق دون حذف تعريفات لازمة.
- [ ] Recovery installer آمن ويرفض الأجهزة والتخطيطات غير المدعومة.
- [ ] Backup/restore موثق.
- [ ] CI وZIP وSHA256 متحقق منها.
- [ ] لا توجد عملية تفليش أو كتابة partitions تمت تلقائيًا.
- [ ] اختبارات الهاتف الحقيقي موثقة أو موسومة NOT TESTED.
- [ ] جميع المخاطر المتبقية معلنة.

---

## أمر التنفيذ

ابدأ الآن بفحص المستودع والفرع والملفات وتقارير البناء السابقة. أنشئ أولًا قائمة بالنواقص المؤكدة والبيانات التي تحتاجها من المالك. ثم أصلح المشكلات بترتيب الأولوية، وابنِ واختبر ووثّق كل مرحلة.

إذا احتجت stock `boot.img` أو DTBO أو معلومات partitions أو logs من الهاتف، اطلب الملف/المعلومة المحددة ولا تخمّن. لا تنتظر نجاح compilation فقط؛ المطلوب Kernel يعمل على Redmi Note 10S. لا تفلّش الهاتف ولا تدّعِ أن النواة ستقلع قبل إثبات ذلك.

**NBKERNEL — Build correctly. Preserve compatibility. Test before release.**
