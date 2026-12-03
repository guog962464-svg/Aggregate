# Node 26.14.0 Android 候选：Brotli 对象和直接输入许可范围

2026-12-04；隔离基线 `fb972bca59190b7bb9c53e262948a3c57fc30257`。仅核 arm64-v8a/API 24 候选中 `libbrotli.a` 的现存材料，不改 BOM 或清单。[Node v26.14.0 官方发布页](https://nodejs.org/en/blog/release/v26.14.0)提供发行包；本地 tar.xz 重算 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。下列比较不重做签名验证，不等于重新构建或构建来源证明。

## 归档和直接输入

对照 static-link inventory、static-link object JSONL、compile-input inventory、现存候选树、固定 Node tar，以及 NDK r30 `llvm-ar t/p`：

- thin archive `out/Release/obj.target/deps/brotli/libbrotli.a` SHA-256 `0f6aba04436e81177c18a9282a2a5c349297b947c53b1b5ac03338c8d3a6a4f9`；35/35 成员的完整顺序与对象清单及 `.ar-file-list` 一致，后者 SHA-256 `8bc1fe2a8286847a55007f22c13acf72b9d7e8c040509aaa95d2658fa8d02706`。35/35 提取 payload 与各对象字节一致；对象 SHA 与两份对象清单一致 35/35，保存的 `.o.d` SHA 与 compile-input inventory 一致 35/35。thin archive 路径影响容器，不能据此主张容器可复现。
- 对每个 `.o.d` 的对象规则解析直接依赖，合并去重 106 文件（35 C + 71 头）；每一条均在 compile-input inventory 按 `source/` 路径对应，106/106 SHA 与候选树一致，106/106 与固定 tar 成员逐字节相同。对象规则中的编译命令使用 `-MMD`，会省略系统头；inventory 的预处理枚举数量不是这里的直接依赖数。本次不重放编译、不证明系统头闭包。
- 静态归档中的成员/输入映射不证明每个输入或 section 留在最终 DSO，更不证明进入发布包。以下逐对象数量只是该对象规则的非系统路径数，不含去重以外的编译器隐式输入。

| 对象 | 直接源 | 对象 SHA-256 | `.o.d` SHA-256 | 规则输入数 |
| --- | --- | --- | --- | --- |
| `constants.o` | `deps/brotli/c/common/constants.c` | `56979c9ffb9a83b555f55f79f74647c406f6bfd7aaf9d24937806751448945d8` | `9e36488dae88b7c429854609c5f887716a96c160056864ceb00830b875096b50` | 5 |
| `context.o` | `deps/brotli/c/common/context.c` | `86fb5de96fe0e02b7390521923e396c3457c554d8add8f2dd82018cf774bf9f7` | `74db99b1449c477f88ae3f157bc7ad61f6310091d8e77ae7b943f0c21809a978` | 5 |
| `dictionary.o` | `deps/brotli/c/common/dictionary.c` | `9af9f79a522dcc2c7b26380c26eab150a258e2bbbe862f944e06aa40fea9b00b` | `48d3038a79167c99f0a3485d0ba5fab02b14072755120f93d6a34ceaa308a6d2` | 6 |
| `platform.o` | `deps/brotli/c/common/platform.c` | `333d455338f37aee3ba8b64cf70c77da9491b2a78fd6fca56d122cc79397b499` | `1b83a844823e432cb68427510eb9ae83bfcbcb75dea0bd30f77c07e679c2f6d1` | 4 |
| `shared_dictionary.o` | `deps/brotli/c/common/shared_dictionary.c` | `5b72e5be086d62b104862d98751f00e06ac7a2ab62760c24714b2e9d8d332839` | `03dc5a82bd826c36c33868c2b859f1e8105568d10b2dc348145a91faeb2ca262` | 8 |
| `transform.o` | `deps/brotli/c/common/transform.c` | `2785d58714ef9aa47a02e0905527fbe0589d61a3a5c316d38fccc81a3e489739` | `5c7afaa8273a09044082b6b8af104580e0b1c5480d15ac834a6a1b306892a9c4` | 5 |
| `bit_reader.o` | `deps/brotli/c/dec/bit_reader.c` | `ea09c26bb97ecf0f25ec4d804ef8d76d483c3fa8ff35c1b0c7d8f1b61d4cbbfb` | `f19ce0eee6b8ea9ce2836ae2441ccc461cced32f196812710065ecc28e38baf0` | 6 |
| `decode.o` | `deps/brotli/c/dec/decode.c` | `2f76d8515924002fb399b6efb6624609236eac5eb40af4434c830f2cda30e4e4` | `71b7799aaf37b2a217afefb3fb746927e87488db29c545145ca67ca253ab4851` | 18 |
| `huffman.o` | `deps/brotli/c/dec/huffman.c` | `8c1874b902ad8192bd0f92ced96b0de68f91df25a69516249c3c7a7f65439456` | `a6ccbe2fecbbb7353b0f876781e1002a285bed4f79d416f6f76c5c0aa1e85274` | 6 |
| `prefix.o` | `deps/brotli/c/dec/prefix.c` | `e702e5e5209de4190ad412da020e08bab4e21d86a5f7dd424a63ff77383042fb` | `dea02270e64db5276947689f1f3084583ae087456c2c2ec07950e9c19f3d87d2` | 8 |
| `state.o` | `deps/brotli/c/dec/state.c` | `d4ee6490ef2451ad4075175f2472e226e6ebcc77f807f075ffc4a36b09d1055a` | `769053f35df132d4c52452b4a2147f627b70554c8f285abc658abddf2637615c` | 11 |
| `static_init.o` | `deps/brotli/c/dec/static_init.c` | `a4521f8028bcead17da7c906ec7bd95d9509b3efeb05c233e375298ac9bb36b0` | `32837ac2a50d1016254ce07990fd8c5a0277cf2719c3326420e6162e6a0f1b58` | 6 |
| `backward_references.o` | `deps/brotli/c/enc/backward_references.c` | `db6111343084ad58f6770a4aad33792e8d81129f4981ec817dbb587df4971201` | `d81a9a9b5c2c954303c4c224c5868dbc9b1fd39ba6581934b206146ad7b73bf4` | 35 |
| `backward_references_hq.o` | `deps/brotli/c/enc/backward_references_hq.c` | `386dca269b77593d11f17f68cee5678853d14ab31ea653f9a3b4dca16908f468` | `22d6394a08f21f47bf0d4ddf98e73246656024490e8946d43589339c6161f97f` | 35 |
| `bit_cost.o` | `deps/brotli/c/enc/bit_cost.c` | `3fa067887c5b75330ae6e03eaad8ebf0c9d41346b6fbe8802c52a3799b2082f7` | `519facf7528e596a3c1643da16fd91f5156a20e1505c824ba435744fb43ae104` | 23 |
| `block_splitter.o` | `deps/brotli/c/enc/block_splitter.c` | `be5f7476218fde924fd801903220388c611a1a429e2bc6aa81f4b3a8d617b59f` | `51864bb3a5ba1103ab25e24829907cad28cf8c0fe73c50c17927a7804e376651` | 26 |
| `brotli_bit_stream.o` | `deps/brotli/c/enc/brotli_bit_stream.c` | `d1fe805e840bbf750335cfacdb7fc00b87b70fda50a1aeff88093ad7d4731584` | `c4a05072e483e9520c2d6d0c105585a7361bee25abdb7c98fef3243a27ef2004` | 27 |
| `cluster.o` | `deps/brotli/c/enc/cluster.c` | `7e51b801d970817b440bfd986ccc786237714776e2231afa0a09cfaa60c6c03d` | `e93b7a7f652206688f7333c1c931409aaf1a7a5a7ff26df64b920d67828b6bc6` | 24 |
| `command.o` | `deps/brotli/c/enc/command.c` | `9dabfb681459fcda6f6688506892cf0563085488385a21d609a0a01dbc794571` | `f554890734cba19772730ceb336d3e374675b00a503becc2786f7d6860dc5b7a` | 17 |
| `compound_dictionary.o` | `deps/brotli/c/enc/compound_dictionary.c` | `1738bd9bfd56963f43bd15346e53270e336e8a17d551f4d5c4b98b970ae12b16` | `e8585d441404d0531b14d09fa760fd84603df5d716f2064ac12ef1047f5eb5ed` | 7 |
| `compress_fragment.o` | `deps/brotli/c/enc/compress_fragment.c` | `a3791d504381ba4837d3eafc703457daa597050c5f8ac3ef298526270a1d18fb` | `97d1f0747e991c9d91b80bb21e06431c623e28905561c4ddfa2c124b248a8b8f` | 28 |
| `compress_fragment_two_pass.o` | `deps/brotli/c/enc/compress_fragment_two_pass.c` | `30b532fbecb37c3987c402e9177654dbd418d9d50ebb141bc39e38347a128338` | `ec0ec50df0868c75560270dfd585a506f7288dd9db22e7fd502386a2bad65c49` | 29 |
| `dictionary_hash.o` | `deps/brotli/c/enc/dictionary_hash.c` | `f9651e1f3d756aa2cabae51d1f9b4b35d201fa819ed2c8af7127a33b969c79a3` | `97b491466aee5eaf39133440888cf51af049b4f6ebe8bbd6a767382c21c4f22b` | 7 |
| `encode.o` | `deps/brotli/c/enc/encode.c` | `c88cad21ca0b65269b60bcae4801d0649cf7c37d42d9c3af744506e69df9406e` | `442030f5c831e4774a112c20a3f78ed8cb367995ea3bedb0297e8332eb65ccf6` | 51 |
| `encoder_dict.o` | `deps/brotli/c/enc/encoder_dict.c` | `2c0da059f0125bcdeeb5f253d38cdf61ba1afb4cb4dec76204e3394518eae3a6` | `cbc0aabffaae4848caf044bfdf76f61212c6bb9670faa0c6fabcd7e25346d9aa` | 33 |
| `entropy_encode.o` | `deps/brotli/c/enc/entropy_encode.c` | `fe25af720da995fe6a3101e25f9b035a38381887db88dc5388af296586869629` | `93b6940c22a5b0bb7f87008ba931f96f2d1df9a12a843967b382eb59fdf1fea9` | 6 |
| `fast_log.o` | `deps/brotli/c/enc/fast_log.c` | `66afb99668526010f96d2e32d099e3e009c543c534c48c31f75ff22c9d8cbe6a` | `be324e172c78be308c02cfc1ace5ce3a90e8fb5a40d505d954bfac3c7a8836f1` | 5 |
| `histogram.o` | `deps/brotli/c/enc/histogram.c` | `c2c4b376ef0b8a7e7ce0fdf6b086e1f8e2ce5318e783d112c3cd81dec478c157` | `32d8d4c9f5a6fbf7923f23d6a3df21848a8ade49e6d11360f21d7aa8a5cdf40a` | 21 |
| `literal_cost.o` | `deps/brotli/c/enc/literal_cost.c` | `120cc229fcbe72c7a2e7806d9c0824ee4082954e069a2d8e873f60a9a4530598` | `1b04970c31e95712fd797e7279b66d9b98c793e4aaf4c969ab486bb024008d4d` | 7 |
| `memory.o` | `deps/brotli/c/enc/memory.c` | `70fd2dec613005e6db24aa5b78adb2d6ef449498ada76454757e0d405cfa30c7` | `6a7552f4cf9753a2ab0d2743d8ffd7d7a66330062a47fc91163ed40f287609d8` | 5 |
| `metablock.o` | `deps/brotli/c/enc/metablock.c` | `1d873669865daaf06e0edb886ccd115f3b9913873d74fb666d5bf85ad9dd57a3` | `94884c2c69214b469e2d90957f5f35d14d62002226c03713b1762c6fe98341a0` | 27 |
| `static_dict.o` | `deps/brotli/c/enc/static_dict.c` | `987129ceead5e716731a564b060b260437dc1c902c4535fcdb385960f2417545` | `1cc7f0a697e6acf8d973b6bb9e71381e5860f251bd609fb89e2b421f92cc2651` | 15 |
| `static_dict_lut.o` | `deps/brotli/c/enc/static_dict_lut.c` | `edcc0fd65a8b4a246cffcaeb73c3adb2c297080bf0fb1636e7b39b01356c5bd2` | `b908f0651b0b85b8cdda4ecc398cb61865a167df62dfeea7686db482b00a306d` | 8 |
| `static_init.o` | `deps/brotli/c/enc/static_init.c` | `df7d2da3668a48e4ad57c53bf2e830a54a1fffa3e837a28b824011b462dc611d` | `832ccb83788aa22f4767f5582648057ee464fa1aac203fe44072a4aa6adc49a5` | 6 |
| `utf8_util.o` | `deps/brotli/c/enc/utf8_util.c` | `a2b4b4196d7e7cd0c36ee7c2c9d340adeca00d15cee11bee4b7b7f3931f934dc` | `9c11350762873aae473745a687a97d3d508c6a7d9f6c14ca916111ae81d0305e` | 5 |

## 许可标记及例外

固定 tar 的 [`deps/brotli/LICENSE`](https://github.com/nodejs/node/blob/v26.14.0/deps/brotli/LICENSE) 与构建树逐字节一致，SHA-256 `3d180008e36922a4e8daec11c34c7af264fed5962d07924aea928c38e8663c94`，也匹配 static-link inventory；文本是 Brotli Authors 的 MIT 许可，要求副本或实质部分保留版权和许可通知。inventory 将来源标为 Brotli 1.2.1、树 `5021321458e49c8500b65381af67f0c6a6601281`，本轮没有独立证明该 tree ID。

逐文件全文检索 `copyright|licen[cs]e|spdx|adapted|derived|public domain`：106 中 99 份显示 Google copyright 和 MIT 标识，其余 7 份没有这些检索标记。35 个直接 C 文件中正是 `c/common/context.c` 没有标记；它定义上下文查找表，包含的 `context.h` 有 MIT 标记，但头文件标记不自动证明该 C 文件或表数据的来源和许可。另六份无标记头是 `c/common/dictionary_inc.h`、`c/common/transform.h`、`c/dec/prefix_inc.h`、`c/enc/dictionary_hash_inc.h`、`c/enc/matching_tag_mask.h`、`c/enc/static_dict_lut_inc.h`；其中数据和表的来源或生成链没有在本轮闭合。

`c/enc/compress_fragment.c:1–4` 标 MIT，但 `:12–13` 明确注明改编自 [Snappy 的 CompressFragment](https://github.com/google/snappy/blob/master/snappy.cc)。该链接指向移动分支，并未固定所用修订；本轮未核原始修订、历史差异或其适用许可，不能把该标记当作改编来源许可已闭合。全文标记检索不能证明没有其他隐含来源、条件编译或数据生成的义务。MIT 仅为已查声明及相邻 LICENSE 所支持的局部工作候选，不能确定整个组件 SPDX、NOTICE、发行选择或法律结论。

## 去重直接输入及当前树 SHA-256

下表中的“MIT 标记”只表明本地文本包含常规 MIT 声明；“未检出”只针对上述检索词。各行均已与固定 tar 字节及 compile-input inventory 比较，不扩大至整个预处理闭包。

| 输入（均在 `deps/brotli/`） | SHA-256 | 标记 |
| --- | --- | --- |
| `c/common/constants.c` | `630f40ca2ac787025175eaf39b9569a60aff6ddec7e5085197e4cb0d43641b0d` | MIT 标记 |
| `c/common/constants.h` | `c9c898542360e811dc44aa9be270d21ce0d18f3ecf45310f3d9f285f3692a59e` | MIT 标记 |
| `c/common/context.c` | `c9aa1acb35af38c90c4a38ba168885b649838236b2d57adb5e76d687bdbe252e` | 未检出 |
| `c/common/context.h` | `2745ef910928a4acd58e1cb98128a0a228fa1812c61e69538c9d393d405bf047` | MIT 标记 |
| `c/common/dictionary.c` | `0890056e4ae595efab6bbf3bf1fd244332e2cfad3adcb9f5793ee29a8f3a18c5` | MIT 标记 |
| `c/common/dictionary.h` | `bfb4f010a2279c53a039ec6f095a12ab62c7d49ab138e385a16caf3904341b10` | MIT 标记 |
| `c/common/dictionary_inc.h` | `55b98973df9dcb353bd78b2b573fb7338ab55d98fb5571ad93939095978768e8` | 未检出 |
| `c/common/platform.c` | `fce95889e6b1d1a91c0baa2ee0f3b83a41b670a4f51a5053185ffbed6bde71fd` | MIT 标记 |
| `c/common/platform.h` | `e7a9b84f71ffe037472729db11e81bee7092f4af5672b21d5bff20f454e84636` | MIT 标记 |
| `c/common/shared_dictionary.c` | `0cf405b0155230e060b9e0855bb22379037362948828b98338f203be07923d0e` | MIT 标记 |
| `c/common/shared_dictionary_internal.h` | `e9e343e5d4ddd0f87a9579aab6796dd82af08639abfda122e874a97e896c6b6a` | MIT 标记 |
| `c/common/static_init.h` | `be55ce94cace1a6c9dd9460ae30a5b7942834fd8c1003ffdef56df0b35dbcfd7` | MIT 标记 |
| `c/common/transform.c` | `47f229a79c3542ea57ec07145d7eaf77300a02816d95695332f9911ea19d6ab3` | MIT 标记 |
| `c/common/transform.h` | `b79dd99d1dcc618c1a4284b74dd04adda099fc3f65f906924991a736e09c125c` | 未检出 |
| `c/common/version.h` | `67783763c494a7fa337f215c858cb4b05b346318186a11160f6382ac3fb078a0` | MIT 标记 |
| `c/dec/bit_reader.c` | `ad4a7608173afe62bc7b36d83768e4ac73dadc4a6272437340ee46e8a61a0d92` | MIT 标记 |
| `c/dec/bit_reader.h` | `f23fbb82054c5e4405e2a262df9cf4c4756b3e0e476ac849c0dd8f741018d161` | MIT 标记 |
| `c/dec/decode.c` | `8d7beeafed5ff9f3f00f6e528e92ad6a36059b3549356bed5a9ca3ee16938438` | MIT 标记 |
| `c/dec/huffman.c` | `b7c973c2918c6765c4eb534c3ae314055d535b6d1fafb021cee5f7eae170aae6` | MIT 标记 |
| `c/dec/huffman.h` | `09f3a1f7608b09df131342c9759f4a63c19b0e784bda5e474ec01eb72699079d` | MIT 标记 |
| `c/dec/prefix.c` | `0a31304f440f7bb2017d52b83ae35cb428cbc5ac2fc172c8eec2fea449c2f7cd` | MIT 标记 |
| `c/dec/prefix.h` | `fe1f3630f78a0ed3f79146a52d8e480c12d130ccfe9781f03d0edc581c3b9e83` | MIT 标记 |
| `c/dec/prefix_inc.h` | `e1ade26b7b1e1e56b1a91af20ef93f81ef7a4ed83e0543fd6d9eb29f5c6d2983` | 未检出 |
| `c/dec/state.c` | `66a7c3d9c01cda374d33d3693ba45d059ff00b12114a8844ee4f2519ba2af14e` | MIT 标记 |
| `c/dec/state.h` | `8937c3799c177eacfaf3c0dba8da8c2558f435d6baffa2d787aec3212eaca041` | MIT 标记 |
| `c/dec/static_init.c` | `a4a308e394fe05a124d919977b3f457a06363615a882dce058f329edcf7dc851` | MIT 标记 |
| `c/dec/static_init.h` | `a4f13d0e5c770ad92fb2d6b8d4a8f93bfe70b1e97352306636a1119a6f44f270` | MIT 标记 |
| `c/enc/backward_references.c` | `2e4320bf880dd0e03781fbd56159da069325da73ad47c1fdae46872b1db41463` | MIT 标记 |
| `c/enc/backward_references.h` | `ab3af6c955add46840b8e920ae2daf5afb971b7c9ad05ad0720bdfc9aabc298b` | MIT 标记 |
| `c/enc/backward_references_hq.c` | `fd418f50cea8f5a579d20b40ff7040e9ff4029e151095f4eaf9c1b6bcf15c680` | MIT 标记 |
| `c/enc/backward_references_hq.h` | `6ffa64b045c878600aa694f92b301cf6ff854e0e79959aeb9e124864789e210d` | MIT 标记 |
| `c/enc/backward_references_inc.h` | `c53d844433d3cd60e4114f9c08c42628c88b3916af39837bf05c59bc85cd433c` | MIT 标记 |
| `c/enc/bit_cost.c` | `544c6af87753f9e540873c2b7984d73297a53576fc0b352b34121687be2f08e4` | MIT 标记 |
| `c/enc/bit_cost.h` | `1336cd6c28117921ad0275a39188d17ee91eb96e8b6e362c940df488ab8068a1` | MIT 标记 |
| `c/enc/bit_cost_inc.h` | `71a2c3736f0039df51ba6b38741356fdbd0792d4f1068adfdaecf0df84f04329` | MIT 标记 |
| `c/enc/block_encoder_inc.h` | `fa99d29142869d28e6b4c471993e44b989f1350a9cfdbed7342f4b915329b9a8` | MIT 标记 |
| `c/enc/block_splitter.c` | `34699e570f752cf0bd2643cb8d6a6b17e79add6856bdaf0b6007927fe509c5b1` | MIT 标记 |
| `c/enc/block_splitter.h` | `f43db7ef733e5c87dd1fe9cef2465e02dde91d0121efae74b2c1c357ed1db267` | MIT 标记 |
| `c/enc/block_splitter_inc.h` | `4fd9d95ac3fc08992d6fe3d9cc7855a62417326046bb0666b8ad7196abd3c944` | MIT 标记 |
| `c/enc/brotli_bit_stream.c` | `ea95e71753a6b1b651e5315013900c5d79eb074245be750d1afc3ec5a8b19982` | MIT 标记 |
| `c/enc/brotli_bit_stream.h` | `747101dc514e7257e06c268bac2de9696fbb36ebc1a05787b67c6a2b52a7376e` | MIT 标记 |
| `c/enc/cluster.c` | `23d58bc8b628c9d168f8911d9304d4964e0f992f68e6d62daefe7eb837b07cb4` | MIT 标记 |
| `c/enc/cluster.h` | `fad2c4dea68fa93cfa61fe2234421163b15e0952446c583053a34a4b70b856bc` | MIT 标记 |
| `c/enc/cluster_inc.h` | `9875a8a2822b029dad7841eea87096b6e059087a066f4b3bc055a402d67f1291` | MIT 标记 |
| `c/enc/command.c` | `3f72daa062889ce5e662993095da5477f47815896867476b3f7b34d3a67fbd9d` | MIT 标记 |
| `c/enc/command.h` | `2e64e8b9ff12ae9be4c711ad25534f9c93b0fbac82f5a843ac42cc0a8168e1fb` | MIT 标记 |
| `c/enc/compound_dictionary.c` | `4046dd0040ad51d4a550a747e5c4643d7cf801de426698e7566e8e2fc0c1c9ae` | MIT 标记 |
| `c/enc/compound_dictionary.h` | `8a1926225d68075c58259260470fe193115748df5419c27b816f86473426cdd5` | MIT 标记 |
| `c/enc/compress_fragment.c` | `0e14cfce93c2a461a5d6be626e9ed30340bab980ccc76f502a23d2c112c7c94f` | MIT 标记 |
| `c/enc/compress_fragment.h` | `3b91f1b14055d1908fcfd03bdc4a7fc52371233bb1c6ff28755f5248f5726a82` | MIT 标记 |
| `c/enc/compress_fragment_two_pass.c` | `938fc18b7a5f1e41f360a167a31a7297920160f08bff92f04d97788c3d32bfd6` | MIT 标记 |
| `c/enc/compress_fragment_two_pass.h` | `aae9785aa1003e14b3eeccc263c4e583c48871577a92bf0662de40763c7fb73e` | MIT 标记 |
| `c/enc/dictionary_hash.c` | `1225337a2bad9cc08d72671757682ec90ab99388f00bfa73cd469a5e6e5e9778` | MIT 标记 |
| `c/enc/dictionary_hash.h` | `a0b125ef70ac49b0d0006aa30a8d226d5f8d1756c82c3c0d50ce08e9ecf4f4a0` | MIT 标记 |
| `c/enc/dictionary_hash_inc.h` | `6effa6998dbb024d12766b9240beb549a8ee50fd6fdadf4a61ec8899eb9ac4d4` | 未检出 |
| `c/enc/encode.c` | `79c4bca6f88d3c8725642c01c7a470d768312d573193a600bd13a02d657b06f7` | MIT 标记 |
| `c/enc/encoder_dict.c` | `2c538ce0bf35bce2f05b270a2f165793661fc7a427d91f355c2722a3dd345b11` | MIT 标记 |
| `c/enc/encoder_dict.h` | `e300e61e3b464c7e572bf1921547949e3cb0e87f24770ff611c75ef8459f398d` | MIT 标记 |
| `c/enc/entropy_encode.c` | `ea15125ed036547e57553a56b04ac50eb91a48424ccc5cf29d13433419fa4723` | MIT 标记 |
| `c/enc/entropy_encode.h` | `d916681f7aa9fe1ed3ec671be2d5b0687e0ac5c67f0f69dd781084746751899e` | MIT 标记 |
| `c/enc/entropy_encode_static.h` | `ff27cd498408d797baa4cd6750b8282c4d70100b4c000346e2a888102451debf` | MIT 标记 |
| `c/enc/fast_log.c` | `7e08232d781a8e4a92f59869a492b0a8982cb3e3c51b2d4be808f59f8643dc88` | MIT 标记 |
| `c/enc/fast_log.h` | `74a76746f3eb2e673411d0563ff22a22575d0be4dcb29da0a5ee2039aed6df43` | MIT 标记 |
| `c/enc/find_match_length.h` | `d03ef29e28f89b4b74124d0315e173014cbd724dcff4d3020a9b2aad0d8e60b7` | MIT 标记 |
| `c/enc/hash.h` | `1bcb3021c7e95b0df62f5c183b34b441de7573eb56fa8073eaba69039948e0c7` | MIT 标记 |
| `c/enc/hash_base.h` | `e51ef6971fe4ab11a58eb524013999645b595779b4519dc6c10af4c333a48d9b` | MIT 标记 |
| `c/enc/hash_composite_inc.h` | `6b77329089219d157954ae229ce438a127e123dec8aff6ca437d73845055abd4` | MIT 标记 |
| `c/enc/hash_forgetful_chain_inc.h` | `2812de9033a6778ab0f44be4da4e250d34a5ca4eb8b2da55fc156ea2edc1d67f` | MIT 标记 |
| `c/enc/hash_longest_match64_inc.h` | `a71bbe70774c94eb46f21574046d1eeb3867052d59ad5fca50d241211a143014` | MIT 标记 |
| `c/enc/hash_longest_match64_simd_inc.h` | `80bd560c616effa04abcb7575089f07705817289a4919c7abbc5600ba39a13b7` | MIT 标记 |
| `c/enc/hash_longest_match_inc.h` | `a36d5a3088b1df99da6bfb9ebfcbc4777647ac4f64f845a224119d85061acab2` | MIT 标记 |
| `c/enc/hash_longest_match_quickly_inc.h` | `0adeeedc0d4b5b2defb841c2f97ad127608a6f94298caa31811f46f38dbd026d` | MIT 标记 |
| `c/enc/hash_longest_match_simd_inc.h` | `afc8d1d0490ab66007fdcca7538cd2070b524c1878e79576151a63da77a8cd2f` | MIT 标记 |
| `c/enc/hash_rolling_inc.h` | `4e8e46bf74dfccb32d3cf05c29b0ada93841ea78d42863f4aec255e164332d68` | MIT 标记 |
| `c/enc/hash_to_binary_tree_inc.h` | `78a8c973f2cdba8085019f7f18c48b5c5d558c797eec5e1104596e452c06d36d` | MIT 标记 |
| `c/enc/histogram.c` | `cf8cbd4310f9b41a718ca200bfd8f7c07159729e51a5aeda1f2f809a954260bf` | MIT 标记 |
| `c/enc/histogram.h` | `12a8632ca3b98350bd9aa38a439a21bf63378bcd867ba43076a5bdebf0fb03b6` | MIT 标记 |
| `c/enc/histogram_inc.h` | `618857bb0d76c2647b26730413ddcf1ddecc63567adb5a1437eb7ff711670a71` | MIT 标记 |
| `c/enc/literal_cost.c` | `70b9efae900d89ba610087113bea9225debbae5db21825a9bad0051c1ea5451b` | MIT 标记 |
| `c/enc/literal_cost.h` | `3504da473324e0d2be76c69b5e9d1ce7d97409ff5920bd3928a05c3de2a47009` | MIT 标记 |
| `c/enc/matching_tag_mask.h` | `3106496cc6baa84f6dab86395002b2638ba64926de7858cd6943afd8b6c7d162` | 未检出 |
| `c/enc/memory.c` | `a491c8110e9e68db26c10e008abfc69c07d6756f2b9c1f56611295aad7a817d2` | MIT 标记 |
| `c/enc/memory.h` | `01ee4983c81f1b935841d4e2ebe2588cf590ea66dcce493b61c7430da8baaec5` | MIT 标记 |
| `c/enc/metablock.c` | `8217f29edd2366110cb235e2e3e7e714ba89c256701bfd0b9bb001e83a7b9391` | MIT 标记 |
| `c/enc/metablock.h` | `f200f4660b5c3670fdde8ed7300bcd7efefdb355e3132bd3b610e3b795061196` | MIT 标记 |
| `c/enc/metablock_inc.h` | `e68583ed633b96aacfae43c4e7810ebebc09af4414cddc49506fcb2069cbe343` | MIT 标记 |
| `c/enc/params.h` | `55f3508a6d8019192a43110b62d9284277e19b9d301cebe7bed27855952d1b25` | MIT 标记 |
| `c/enc/prefix.h` | `706a1973c2229d03eb350dcc2e6909a94175eb8581a9f890d9bda45fcc0f544d` | MIT 标记 |
| `c/enc/quality.h` | `b6dfb3e8433dfbb97693aa02f551870c7739e7645fcf6d9322631e02ea09c35d` | MIT 标记 |
| `c/enc/ringbuffer.h` | `f67876b441464cd931fb7db0c84d05fc7ac570c47ca9872751ae9c7c7c4a2455` | MIT 标记 |
| `c/enc/state.h` | `c7996820e3f166650e2fb9187c0f94a8a5e21bf353dbdd1c783f22e428904f9e` | MIT 标记 |
| `c/enc/static_dict.c` | `9810eb7f9ab63a5720bb4a7fd089f3cbe787b10875129f1d1ed1021bc2416724` | MIT 标记 |
| `c/enc/static_dict.h` | `4362117cf788185ead13cd181a0d7db437a05a2cdc619646f93ff3721d53ca3c` | MIT 标记 |
| `c/enc/static_dict_lut.c` | `c06f693a31fe244858d0ec8268387657800ef42c768571be9e96fef26951d988` | MIT 标记 |
| `c/enc/static_dict_lut.h` | `be10d9c9481e915424ea79e29c2e18f5dac9cb4e18a5fb07eeb7a7fb9b1637b2` | MIT 标记 |
| `c/enc/static_dict_lut_inc.h` | `561574bed6ff61709e20a196b611825f239aa79cd1c54c96b96757162edcd3d4` | 未检出 |
| `c/enc/static_init.c` | `c62f0f3c81ea6bd198e5dff2f804e78a94ac10bf78cf5c1dbb72b28ab5a0cddd` | MIT 标记 |
| `c/enc/static_init.h` | `f853f6739633044ac6acc27e0ba074b315e230a4f99aac46a98b53880af24441` | MIT 标记 |
| `c/enc/utf8_util.c` | `15c394fe3284863e026511f8ba62dfe75148f286f59e2a8fd2f744bc00c8cda9` | MIT 标记 |
| `c/enc/utf8_util.h` | `915db224b31b09c311f77776dc5c1a83c73101780349c653551493059212f795` | MIT 标记 |
| `c/enc/write_bits.h` | `b2af9a0a4da30b47981cc63d29eefb27a85c86e257d7e2c120b7f6ac1efdb060` | MIT 标记 |
| `c/include/brotli/decode.h` | `e2f5fdc3ae41e6b7e8986538e421ae79c095541bacf32f2bbfccf8e056405444` | MIT 标记 |
| `c/include/brotli/encode.h` | `f1842e38da557efac517a35f1b27d288d464a723ef50316d3d20fe03f6046c06` | MIT 标记 |
| `c/include/brotli/port.h` | `72b484d7a2561f3a9ad35ebd0d4f97f7a2d9863b619782ada5b083a4b6f40df5` | MIT 标记 |
| `c/include/brotli/shared_dictionary.h` | `86230f0aaf533044d85d92f84b5aec8b7e4e231d4b64b098604083e7866e8097` | MIT 标记 |
| `c/include/brotli/types.h` | `ebbd136dc411cc8167636d6f54b66ad0c234dc18989265c37a28c242eaae2efd` | MIT 标记 |

尚未闭合：未标记文件及生成数据来源、Snappy 具体修订及适用条款、系统头、实际链接保留、上游/发行构建 provenance、完整 NOTICE 和法律复核。本次仅静态读取和哈希对照，未构建、测试或操作设备。
