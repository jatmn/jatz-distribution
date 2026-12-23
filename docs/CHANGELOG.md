# Changelog

## [0.1.17](https://github.com/jatmn/jatz-distribution/compare/v0.1.16...v0.1.17) (2026-12-23)


### Bug Fixes

* **ci:** read the Pullfrog payload version from the action pin ([1bd620f](https://github.com/jatmn/jatz-distribution/commit/1bd620f4839adc020d26696ad80ca2e632699061))


### Maintenance

* **deps:** bump pullfrog/pullfrog from 0.1.153 to 0.1.183 ([607a5cc](https://github.com/jatmn/jatz-distribution/commit/607a5ccbd918851863db368a5a90a47553e6b6dd))

## [0.1.16](https://github.com/jatmn/jatz-distribution/compare/v0.1.15...v0.1.16) (2026-12-20)


### Bug Fixes

* keep bay steering off ordinary freighter commands ([b54d9b5](https://github.com/jatmn/jatz-distribution/commit/b54d9b54dad911c05bca69776cfd5803508cb5bd))
* keep dry Vortizers facing along straight magnetic roads ([f215dbb](https://github.com/jatmn/jatz-distribution/commit/f215dbb0ea7b89b30a7df18ed2a021283cdb53b3))
* keep dry Vortizers facing along straight magnetic roads ([473928f](https://github.com/jatmn/jatz-distribution/commit/473928f9a8ace8fa267d5405347c22a21eeb2f1c))
* keep loaded freighters committed to their requester ([7a8447a](https://github.com/jatmn/jatz-distribution/commit/7a8447afeb364eba2ad9e13772cd04ad74c819b5))
* keep loaded freighters committed to their requester ([044ef24](https://github.com/jatmn/jatz-distribution/commit/044ef2444769ea14a1bd3ca80a006ab595126499))
* keep Quinityn validation independent of the sprite packager's root ([0c1d515](https://github.com/jatmn/jatz-distribution/commit/0c1d51559986af11357d708a5c4a630b97a10afa))
* keep Quinityn validation independent of the sprite packager’s root ([cbd6a52](https://github.com/jatmn/jatz-distribution/commit/cbd6a527541328087be783605b80042107756353))
* line up freighters for one-tile loading bays ([00fc25a](https://github.com/jatmn/jatz-distribution/commit/00fc25a8fbb7ae3b7b8878960c6e519677359466))
* line up freighters for one-tile loading bays ([75fbe9d](https://github.com/jatmn/jatz-distribution/commit/75fbe9d3558ad759b7f1a12779facfbe4336fcec))
* retry a missed final turn into a depot ([c26c7bc](https://github.com/jatmn/jatz-distribution/commit/c26c7bc6ed3c663f4b1f9f5c5ac88922e79f22b1))


### Documentation

* explain how to set up both freighter types ([1640ab7](https://github.com/jatmn/jatz-distribution/commit/1640ab7c3868ac509a149edd60e1c5da828a780a))
* record the Quinityn validator regression check ([5dcbc3e](https://github.com/jatmn/jatz-distribution/commit/5dcbc3e86c58f18f39c546a6becce62ff84ff6e1))
* refresh in-game media and show road tunnels ([2343bf4](https://github.com/jatmn/jatz-distribution/commit/2343bf4907b51b8172be3ddaab422c6f0bd23b89))
* refresh in-game media and show road tunnels ([bb80a14](https://github.com/jatmn/jatz-distribution/commit/bb80a14d2d6a1cea0c9e0a0c79ade9d6621924dc))

## [0.1.15](https://github.com/jatmn/jatz-distribution/compare/v0.1.14...v0.1.15) (2026-12-20)


### Features

* add Space Age maglev freighters and magnetic roads ([51b738a](https://github.com/jatmn/jatz-distribution/commit/51b738a272ff8914b1c75c4a7927af873e052dcc))
* add Vortizer freighters and magnetic roads for Space Age ([9e3ee3a](https://github.com/jatmn/jatz-distribution/commit/9e3ee3ab0709406564d948c3fec2edc1e954a9c3))
* show both freighters on shared research and the README ([408843d](https://github.com/jatmn/jatz-distribution/commit/408843df2118ab5ad6bdf84387cbe91a586fdbd4))


### Bug Fixes

* count only matching robot pickups after a fleet switch ([7c2b674](https://github.com/jatmn/jatz-distribution/commit/7c2b674307f1d3a6fc200c91169d4d0c5fcc9fc3))
* preserve magnetic road terrain and match depot orders to the fleet ([f303724](https://github.com/jatmn/jatz-distribution/commit/f303724a10b4f39e03eff85fdb4a2bf7dd84cbfc))
* show Vortizer icons in settings and share the road stack size ([1f0ad48](https://github.com/jatmn/jatz-distribution/commit/1f0ad485d72ddfd0c4287b4f5625a250a4d9178c))
* support Vortizer freighters in Blueprint Sandboxes labs ([c8318d3](https://github.com/jatmn/jatz-distribution/commit/c8318d39eb30d152456bdfc7a53f1d08520e5bfa))
* wait for depot space and destroy active freighters when requests change ([#188](https://github.com/jatmn/jatz-distribution/issues/188)) ([73b112a](https://github.com/jatmn/jatz-distribution/commit/73b112a561a559b4d8d109a029791ce75a84f9b5))


### Documentation

* allow Bun’s installer in the pinned npm command ([51caeb3](https://github.com/jatmn/jatz-distribution/commit/51caeb3d9193eabaed60122b5624fe2b8399c60a))
* show how to run Vortizer deliveries on the Mod Portal and in the guide ([361b295](https://github.com/jatmn/jatz-distribution/commit/361b2958ba9937f73eb5919585424151bcb66393))
* simplify the Vortizer introduction and remove the mock delivery ([1d047f5](https://github.com/jatmn/jatz-distribution/commit/1d047f577a70bf8ac333014a3e0039c6613c5a8b))


### Tests

* preserve release artifacts when the Bun ZIP writer fails ([1e6962e](https://github.com/jatmn/jatz-distribution/commit/1e6962eafce6d0f8341af4bd2cf4959bb2ff41a9))


### Build

* pin the ZIP writer and test host compression changes ([f60adc8](https://github.com/jatmn/jatz-distribution/commit/f60adc824b5000962e5a884a26daac9fbff264b5))
* write reproducible mod archives with Bun 1.5 ([4881bb9](https://github.com/jatmn/jatz-distribution/commit/4881bb92ac7607dde2d21a4ed98d53ee07326b4e))
* write reproducible mod archives with Bun 1.5 ([971588a](https://github.com/jatmn/jatz-distribution/commit/971588a8aec8fd6c660a513875aab116950a91fb))


### Maintenance

* **deps:** bump googleapis/release-please-action from 5.0.0 to 5.0.2 ([89f77a4](https://github.com/jatmn/jatz-distribution/commit/89f77a43de27d33cf8ae5a513075fbc52b0ae04b))
* **deps:** bump googleapis/release-please-action from 5.0.0 to 5.0.2 ([83fc215](https://github.com/jatmn/jatz-distribution/commit/83fc2157ece4f8a2af1a176fae94646042824402))
* **deps:** bump the codeql-action group with 2 updates ([0ae12b6](https://github.com/jatmn/jatz-distribution/commit/0ae12b6da113e1ec827bdb9d0afefbfd75fa1be4))
* **deps:** bump the codeql-action group with 2 updates ([83c5ae0](https://github.com/jatmn/jatz-distribution/commit/83c5ae03dc8bc603ede6bbb9ab96b3ccc15569de))

## [0.1.14](https://github.com/jatmn/jatz-distribution/compare/v0.1.13...v0.1.14) (2026-12-12)


### Bug Fixes

* edge worn pavement with crushed stone and darken freighter tires ([#183](https://github.com/jatmn/jatz-distribution/issues/183)) ([b27efe9](https://github.com/jatmn/jatz-distribution/commit/b27efe9db7a606285fa980032be344f23fab7e4e))
* give the freighter a short hood and smooth cargo bays ([#182](https://github.com/jatmn/jatz-distribution/issues/182)) ([cd323ce](https://github.com/jatmn/jatz-distribution/commit/cd323ce50c7fd2ea60715accbe72b33d0130c167))
* lower Rotary depots and align round tanks with their pipes ([#181](https://github.com/jatmn/jatz-distribution/issues/181)) ([30eb9ae](https://github.com/jatmn/jatz-distribution/commit/30eb9ae6679c19980595005002fa9fa7df10b8ad))


### Performance

* optimize mega-scale UPS hot paths and fix storage memory leaks ([#175](https://github.com/jatmn/jatz-distribution/issues/175)) ([a278843](https://github.com/jatmn/jatz-distribution/commit/a278843e93c1196ff2028f64a75bdd01e19b7ced))


### Refactoring

* modularize logistics and depot GUI scripts ([#177](https://github.com/jatmn/jatz-distribution/issues/177)) ([b337426](https://github.com/jatmn/jatz-distribution/commit/b3374263cf6fa21db47dc6e3d7c040a2e62fb12f))


### Tests

* add stateful property-test invariant fuzzer and fix P-then-R removal leak ([#176](https://github.com/jatmn/jatz-distribution/issues/176)) ([926d8af](https://github.com/jatmn/jatz-distribution/commit/926d8af57f76b6d12b7ff72a308ff3be93f96b8a))
* prune redundant tests and cut Mod/UPS CI test runtime in half ([#178](https://github.com/jatmn/jatz-distribution/issues/178)) ([23f3448](https://github.com/jatmn/jatz-distribution/commit/23f3448fa1268b00c5ff57e469421a2496f43c63))


### CI

* **release:** backport shared note-copy and date guards ([#174](https://github.com/jatmn/jatz-distribution/issues/174)) ([daa914d](https://github.com/jatmn/jatz-distribution/commit/daa914df0df2c2e3bf88b0aa3cb19b5e3f14ad47))
* **release:** port settled release-metadata backlog fixes ([#179](https://github.com/jatmn/jatz-distribution/issues/179)) ([d541265](https://github.com/jatmn/jatz-distribution/commit/d541265a9eb06c71e384917f2e7921c9006a0548))
* **release:** stamp Pacific refresh date in changelog and info.json ([#171](https://github.com/jatmn/jatz-distribution/issues/171)) ([731b643](https://github.com/jatmn/jatz-distribution/commit/731b643cd7fd721ca75f3816b9fa3c656d192828))

## [0.1.13](https://github.com/jatmn/jatz-distribution/compare/v0.1.12...v0.1.13) (2026-12-06)


### Bug Fixes

* dispatch liquid storage fleets more often ([#168](https://github.com/jatmn/jatz-distribution/issues/168)) ([67269d6](https://github.com/jatmn/jatz-distribution/commit/67269d6fa14e373534d4a66f5a0bb370f89a2ea6))

## [0.1.12](https://github.com/jatmn/jatz-distribution/compare/v0.1.11...v0.1.12) (2026-12-06)


### Features

* add storage depot logistic filters ([#163](https://github.com/jatmn/jatz-distribution/issues/163)) ([45dd7c8](https://github.com/jatmn/jatz-distribution/commit/45dd7c80778bf85a18f9b6d2d7e6df2479bca279))
* support Asphalt Roads Patched for freighters ([#162](https://github.com/jatmn/jatz-distribution/issues/162)) ([c202bdc](https://github.com/jatmn/jatz-distribution/commit/c202bdc6219dc03e6ca69ea9c9cb048b9d9f98c0))


### Bug Fixes

* configure depot ghosts in remote view ([#161](https://github.com/jatmn/jatz-distribution/issues/161)) ([f4e5c12](https://github.com/jatmn/jatz-distribution/commit/f4e5c1238eb7e5337ce77744921b52521772503f))
* **gui:** show storage stock and filter network depots ([#165](https://github.com/jatmn/jatz-distribution/issues/165)) ([d16f709](https://github.com/jatmn/jatz-distribution/commit/d16f7097d1514f305076b78a7a6796cbbe2b9188))

## [0.1.11](https://github.com/jatmn/jatz-distribution/compare/v0.1.10...v0.1.11) (2026-12-04)


### Features

* **circuit:** expand depot circuit output signals ([#160](https://github.com/jatmn/jatz-distribution/issues/160)) ([342a4aa](https://github.com/jatmn/jatz-distribution/commit/342a4aa64aded4ce87013c66f9ea39f549713400))
* **depot:** collect unrequested cargo with storage depots ([#145](https://github.com/jatmn/jatz-distribution/issues/145)) ([a278f6d](https://github.com/jatmn/jatz-distribution/commit/a278f6de9760f7bbce7254e362fea989ab3219cc))
* **depot:** offer unrequested items for storage pickup ([#143](https://github.com/jatmn/jatz-distribution/issues/143)) ([80b4c1d](https://github.com/jatmn/jatz-distribution/commit/80b4c1d335aade735680d809d85b1bd5057472d7))
* **depot:** set a minimum number of items per load ([#144](https://github.com/jatmn/jatz-distribution/issues/144)) ([f55b7a8](https://github.com/jatmn/jatz-distribution/commit/f55b7a862bdf6686db32c8de5df1d3ce876afa66))
* **gui:** reorganize depot settings windows into labeled sections ([#150](https://github.com/jatmn/jatz-distribution/issues/150)) ([6cb0e6f](https://github.com/jatmn/jatz-distribution/commit/6cb0e6f3d9798afe592afa279468f270d7d4e2e4))
* pin the freighter network window and open it on the viewed surface ([#119](https://github.com/jatmn/jatz-distribution/issues/119)) ([f9acaff](https://github.com/jatmn/jatz-distribution/commit/f9acaff41ba8557cdbbda5d6f01b050a300eb5cb))


### Bug Fixes

* **depot:** add Storage depot slot count setting ([#158](https://github.com/jatmn/jatz-distribution/issues/158)) ([34e9bfe](https://github.com/jatmn/jatz-distribution/commit/34e9bfee3835ee1737f64b86608dd65bf9ab6797))
* **depot:** normalize request quantity leading zeros ([#142](https://github.com/jatmn/jatz-distribution/issues/142)) ([2692299](https://github.com/jatmn/jatz-distribution/commit/26922997ae022b3c0991d398eed0cae45243bab0))
* **depot:** paint storage depots yellow ([#151](https://github.com/jatmn/jatz-distribution/issues/151)) ([d4df123](https://github.com/jatmn/jatz-distribution/commit/d4df123a08895a70899c312996d8fdfb73d32d04))
* **depot:** rank storage first and default priority to 5 ([#149](https://github.com/jatmn/jatz-distribution/issues/149)) ([f2d1b50](https://github.com/jatmn/jatz-distribution/commit/f2d1b50c0a19fc178ae6099eba587c1ea9904e5f))
* **gui:** make depot load controls mutually exclusive ([#159](https://github.com/jatmn/jatz-distribution/issues/159)) ([843eba9](https://github.com/jatmn/jatz-distribution/commit/843eba9e5bdb87c2a7be6fd10e6d8c14b375e490))
* resolve the open CodeQL code scanning alerts ([#130](https://github.com/jatmn/jatz-distribution/issues/130)) ([3749823](https://github.com/jatmn/jatz-distribution/commit/3749823a0077904289518dc5c98f5610ccef4aea))


### Documentation

* tidy documentation, fix stale code comments, make the README match the Mod Portal page ([#117](https://github.com/jatmn/jatz-distribution/issues/117)) ([5b454a0](https://github.com/jatmn/jatz-distribution/commit/5b454a074ffb8bc4fcf1f6ff07e6da63f99f7ac1))


### Tests

* simulate waits in the release branch guard ([#124](https://github.com/jatmn/jatz-distribution/issues/124)) ([5304245](https://github.com/jatmn/jatz-distribution/commit/53042459e884a3e7df3ca306c5daa84b80ae52ec))


### CI

* add hk hooks for local static checks ([#128](https://github.com/jatmn/jatz-distribution/issues/128)) ([bc9a998](https://github.com/jatmn/jatz-distribution/commit/bc9a998216b2ebbba7175c82cae54f8366b5da44))
* cancel superseded pull request runs ([#127](https://github.com/jatmn/jatz-distribution/issues/127)) ([aaab91f](https://github.com/jatmn/jatz-distribution/commit/aaab91f31a2a17ea95a65648c82a1d3149c4adc0))
* compare UPS emulations on separate cores ([#125](https://github.com/jatmn/jatz-distribution/issues/125)) ([918b9b5](https://github.com/jatmn/jatz-distribution/commit/918b9b540b9e2f86783f1bf081b0ada1b24061d9))
* enable owner-only Pullfrog reviews ([#131](https://github.com/jatmn/jatz-distribution/issues/131)) ([daa1825](https://github.com/jatmn/jatz-distribution/commit/daa1825bf2c5d4c356028467db1f90060cf5a663))
* fail dependency downloads on the first error ([#129](https://github.com/jatmn/jatz-distribution/issues/129)) ([5602094](https://github.com/jatmn/jatz-distribution/commit/5602094ff75519095f45e9fe9be753605769c358))
* retry transient artwork dependency downloads ([#154](https://github.com/jatmn/jatz-distribution/issues/154)) ([3ea0473](https://github.com/jatmn/jatz-distribution/commit/3ea0473ee8354804c1c1f1aaa5f5cae87c99b10d))
* reuse the verified Lua 5.2 package ([#123](https://github.com/jatmn/jatz-distribution/issues/123)) ([c3174b5](https://github.com/jatmn/jatz-distribution/commit/c3174b521914e8817ef427bcb4761194e103c827))
* run the full suite on merge groups ([#126](https://github.com/jatmn/jatz-distribution/issues/126)) ([2154949](https://github.com/jatmn/jatz-distribution/commit/2154949782b5fad7a2a4fc47106e63e0df018aec))
* skip the UPS benchmark on Dependabot pull requests ([#157](https://github.com/jatmn/jatz-distribution/issues/157)) ([5d72bb5](https://github.com/jatmn/jatz-distribution/commit/5d72bb5ce37398f3271f3f9aaf517b57d32a954f))


### Maintenance

* **deps:** bump CodeQL Action from 4.39.3 to 4.39.4 ([#132](https://github.com/jatmn/jatz-distribution/issues/132)) ([fa6e8ec](https://github.com/jatmn/jatz-distribution/commit/fa6e8ecbf5a78006c62b3cb927802ee3b41a6905))
* **deps:** bump numpy from 2.5.4 to 2.5.5 ([#121](https://github.com/jatmn/jatz-distribution/issues/121)) ([67e07f0](https://github.com/jatmn/jatz-distribution/commit/67e07f04b2d53187a73d3d3c7d99c0157e047d67))
* **deps:** bump openexr from 3.5.3 to 3.5.4 ([#122](https://github.com/jatmn/jatz-distribution/issues/122)) ([71d430e](https://github.com/jatmn/jatz-distribution/commit/71d430e4481cfbffb8d1fd10602f87dd2d2fa531))
* **deps:** bump openexr from 3.5.4 to 3.5.5 ([#134](https://github.com/jatmn/jatz-distribution/issues/134)) ([ed92726](https://github.com/jatmn/jatz-distribution/commit/ed927263ddd2cc36706880a8eaddb4bbad85c703))
* **deps:** bump pullfrog/pullfrog from 0.1.125 to 0.1.130 ([#120](https://github.com/jatmn/jatz-distribution/issues/120)) ([bfca50d](https://github.com/jatmn/jatz-distribution/commit/bfca50dad4bcb8d902a8df271d644a3af3a669a5))
* **deps:** bump pullfrog/pullfrog from 0.1.130 to 0.1.141 ([#135](https://github.com/jatmn/jatz-distribution/issues/135)) ([8ff657a](https://github.com/jatmn/jatz-distribution/commit/8ff657a7404695f410c2c22f1592e4c73292431a))
* **deps:** bump pullfrog/pullfrog from 0.1.141 to 0.1.153 ([#137](https://github.com/jatmn/jatz-distribution/issues/137)) ([208db3f](https://github.com/jatmn/jatz-distribution/commit/208db3fc82ca108b3c833047dc6cf4d47a57e0f1))
* **deps:** bump the codeql-action group with 2 updates ([#136](https://github.com/jatmn/jatz-distribution/issues/136)) ([4af5b44](https://github.com/jatmn/jatz-distribution/commit/4af5b446e5e7e3c296d4fd0f7e989bd30f11fac2))

## [0.1.10](https://github.com/jatmn/jatz-distribution/compare/v0.1.9...v0.1.10) (2026-11-17)


### Features

* polish freighter network GUI (validation needed) ([#115](https://github.com/jatmn/jatz-distribution/issues/115)) ([c3dbf2e](https://github.com/jatmn/jatz-distribution/commit/c3dbf2ec28644f4c54ad2b2d8f0462788eefb453))

## [0.1.9](https://github.com/jatmn/jatz-distribution/compare/v0.1.8...v0.1.9) (2026-11-16)


### Features

* add supply and demand overview to the freighter network GUI ([#113](https://github.com/jatmn/jatz-distribution/issues/113)) ([51c25b6](https://github.com/jatmn/jatz-distribution/commit/51c25b67643c4f1e07bf8ea57575f67f6d272d3b))
* let buffers pull from lower-priority buffers ([#112](https://github.com/jatmn/jatz-distribution/issues/112)) ([dcc4818](https://github.com/jatmn/jatz-distribution/commit/dcc48181989170d6ea9b93b4a956c85e79399260))


### Bug Fixes

* absorb freighters dropped into depots with Z immediately ([#114](https://github.com/jatmn/jatz-distribution/issues/114)) ([14d8196](https://github.com/jatmn/jatz-distribution/commit/14d81968b3a33cb0fd2534e851f5fc25343f4487))
* follow road laid and removed tile by tile, not with a flood ([#110](https://github.com/jatmn/jatz-distribution/issues/110)) ([98be4f1](https://github.com/jatmn/jatz-distribution/commit/98be4f1b9a04b5859c2453b76c9e81466e8299e0))
* keep request and buffer depots a script swaps with apply_upgrade ([#108](https://github.com/jatmn/jatz-distribution/issues/108)) ([445f7ca](https://github.com/jatmn/jatz-distribution/commit/445f7ca29f36244ab6d6754fb3cadf11bb287dc6))
* stop a crash when a depot is replaced with the last one in hand ([#107](https://github.com/jatmn/jatz-distribution/issues/107)) ([a826850](https://github.com/jatmn/jatz-distribution/commit/a826850320c5b1f5b2f3658c895fb0a56628f9be))
* stop stutters from large depot groups and from removing road ([#106](https://github.com/jatmn/jatz-distribution/issues/106)) ([ae2643e](https://github.com/jatmn/jatz-distribution/commit/ae2643e0a70b5cc497f1dd88cb247627b8156d59))
* stop the stutters left after road removal, in large depot groups and with a busy pathfinder ([#111](https://github.com/jatmn/jatz-distribution/issues/111)) ([979c092](https://github.com/jatmn/jatz-distribution/commit/979c0922429c5ddb0d795f3747e31fbcf809a5e4))

## [0.1.8](https://github.com/jatmn/jatz-distribution/compare/v0.1.7...v0.1.8) (2026-11-15)


### Features

* add a freighter network window to the shortcut bar ([#105](https://github.com/jatmn/jatz-distribution/issues/105)) ([99d5261](https://github.com/jatmn/jatz-distribution/commit/99d5261c55660d44656dc1ca9ea5508e96a2436f))
* let request and buffer depots replace each other in place ([#103](https://github.com/jatmn/jatz-distribution/issues/103)) ([be2531b](https://github.com/jatmn/jatz-distribution/commit/be2531b84502c9bbbbf07d486981eb166c29c79f))
* liquid request depot tank size, and freighter storage for liquid depots ([#102](https://github.com/jatmn/jatz-distribution/issues/102)) ([9668de2](https://github.com/jatmn/jatz-distribution/commit/9668de296d2400c00a0a4c40d8d80b0d4259a2ed))
* stack road to 250 and send 2 stacks of it a rocket, as startup settings ([#98](https://github.com/jatmn/jatz-distribution/issues/98)) ([8a1a1db](https://github.com/jatmn/jatz-distribution/commit/8a1a1dbc7cf71905684e17939add21e3ac0bb6df))
* support quality for requests, freighters and depots ([#94](https://github.com/jatmn/jatz-distribution/issues/94)) ([1e4a5b6](https://github.com/jatmn/jatz-distribution/commit/1e4a5b643efeb7e90d8a2a2acaa11cd10ac4fa8d))


### Bug Fixes

* keep road from being laid through cliffs ([#99](https://github.com/jatmn/jatz-distribution/issues/99)) ([4bad29b](https://github.com/jatmn/jatz-distribution/commit/4bad29b00f7fce4c92809ddc4ddc4bb9e0b2212c))
* show freighter research bonuses beside the Bonuses window ([#101](https://github.com/jatmn/jatz-distribution/issues/101)) ([016bc60](https://github.com/jatmn/jatz-distribution/commit/016bc60fc762a541be01dec1cfaa5946c271bb7e))
* stop refilling request and buffer depots marked for deconstruction ([#100](https://github.com/jatmn/jatz-distribution/issues/100)) ([26a2ee2](https://github.com/jatmn/jatz-distribution/commit/26a2ee23fef495fc6baa096007b3f49500ebef90))

## [0.1.7](https://github.com/jatmn/jatz-distribution/compare/v0.1.6...v0.1.7) (2026-11-14)


### Features

* add a startup setting for "Full loads only" on new depots ([#96](https://github.com/jatmn/jatz-distribution/issues/96)) ([2c7d0a7](https://github.com/jatmn/jatz-distribution/commit/2c7d0a7bae40f6d2fce6f72e716ef4cfb5a428f6))
* add startup settings for new requests' default amount ([#92](https://github.com/jatmn/jatz-distribution/issues/92)) ([b620fcd](https://github.com/jatmn/jatz-distribution/commit/b620fcdfcf803ae4eb2dab0c38c19632ff5fe691))


### Bug Fixes

* plan routes through road tunnels by measured road length ([#97](https://github.com/jatmn/jatz-distribution/issues/97)) ([1fb8f9d](https://github.com/jatmn/jatz-distribution/commit/1fb8f9d133d4fa8bd5b6b7b0ab9c92c62be1d674))
* show freighters violet and roads light green on the map ([#95](https://github.com/jatmn/jatz-distribution/issues/95)) ([9c4d6f9](https://github.com/jatmn/jatz-distribution/commit/9c4d6f96b33cf9f0815ae401cffb1c69e361a835))


### Refactoring

* make runtime lifecycle states explicit ([#89](https://github.com/jatmn/jatz-distribution/issues/89)) ([e5b329a](https://github.com/jatmn/jatz-distribution/commit/e5b329a99cc64b145706f571213b6af5293a2088))


### Maintenance

* **deps:** bump actions/github-script from 8.0.0 to 9.0.0 ([#90](https://github.com/jatmn/jatz-distribution/issues/90)) ([f2f6ca2](https://github.com/jatmn/jatz-distribution/commit/f2f6ca288f22b5e587ab526c2f59d19f1bee8891))
* **deps:** bump pullfrog/pullfrog from 0.1.122 to 0.1.125 ([#91](https://github.com/jatmn/jatz-distribution/issues/91)) ([2ce24b6](https://github.com/jatmn/jatz-distribution/commit/2ce24b6bdb53ee0b57cf7bfbe653c17b2c2f8be9))

## [0.1.6](https://github.com/jatmn/jatz-distribution/compare/v0.1.5...v0.1.6) (2026-11-09)


### Features

* set freighter loads to 2 stacks and 4500 fluid ([#87](https://github.com/jatmn/jatz-distribution/issues/87)) ([6d1f1a0](https://github.com/jatmn/jatz-distribution/commit/6d1f1a0082ddf1ef344e8e33fea2952bd890f2bd))


### Bug Fixes

* don't send liquid freighters for almost nothing ([#83](https://github.com/jatmn/jatz-distribution/issues/83)) ([b0b41b4](https://github.com/jatmn/jatz-distribution/commit/b0b41b412b9b52f68895404dfb2cafbfa5f5b48f))
* let freighters drive on out of west- and north-facing tunnel mouths ([#84](https://github.com/jatmn/jatz-distribution/issues/84)) ([6eec54c](https://github.com/jatmn/jatz-distribution/commit/6eec54c49c6c017a830f069293d47cbb9e68455b))
* show the player's inventory on liquid depots ([#85](https://github.com/jatmn/jatz-distribution/issues/85)) ([38253be](https://github.com/jatmn/jatz-distribution/commit/38253beca8823fa2be7e15fb1f99cd629f39e95c))


### CI

* keep pull requests from editing changelog.txt ([#88](https://github.com/jatmn/jatz-distribution/issues/88)) ([557d972](https://github.com/jatmn/jatz-distribution/commit/557d9725b7248725aa3ef0dfacc861a5c13085ec))

## [0.1.5](https://github.com/jatmn/jatz-distribution/compare/v0.1.4...v0.1.5) (2026-11-08)


### Features

* give destroyed depots and freighters their own wrecks ([#80](https://github.com/jatmn/jatz-distribution/issues/80)) ([c47c78e](https://github.com/jatmn/jatz-distribution/commit/c47c78e4aacb7e0eed02aa7d72be8c86999617a7))
* let logistic robots use provider and buffer depots ([#79](https://github.com/jatmn/jatz-distribution/issues/79)) ([65e2b35](https://github.com/jatmn/jatz-distribution/commit/65e2b356efdea635cd737a90a28b807537230e9c))
* let players set item and fuel depot slots and the fuel depot's tank size ([#78](https://github.com/jatmn/jatz-distribution/issues/78)) ([c90a080](https://github.com/jatmn/jatz-distribution/commit/c90a0800ae1db9b7d26fd20d6b4da5b9fa28afc0))
* road tunnels that freighters drive through under the factory ([#81](https://github.com/jatmn/jatz-distribution/issues/81)) ([19e7e69](https://github.com/jatmn/jatz-distribution/commit/19e7e6954962ab0de22815c772edf10e7bd6bef3))


### Bug Fixes

* cap item depot requests at what their chest holds ([#77](https://github.com/jatmn/jatz-distribution/issues/77)) ([542cdca](https://github.com/jatmn/jatz-distribution/commit/542cdca555431c81fa5b419dc76707112dfadba7))


### Refactoring

* split scripts/logistics.lua into modules, and guard the 200-local limit ([#75](https://github.com/jatmn/jatz-distribution/issues/75)) ([9a20dc3](https://github.com/jatmn/jatz-distribution/commit/9a20dc38657888b347a9c271ab9494b8d7a3b498))

## [0.1.4](https://github.com/jatmn/jatz-distribution/compare/v0.1.3...v0.1.4) (2026-11-08)


### Features

* add a "Full loads only" setting to request and buffer depots ([#68](https://github.com/jatmn/jatz-distribution/issues/68)) ([4c400e4](https://github.com/jatmn/jatz-distribution/commit/4c400e457a0c9ff75c93281ed5d9608dd2259895))
* lower the depots so they hide less of what stands behind them ([#76](https://github.com/jatmn/jatz-distribution/issues/76)) ([6f0c861](https://github.com/jatmn/jatz-distribution/commit/6f0c8619344dbdb0b7a062e259340828f0888ff9))
* run 50% faster on road, as on Transport Drones' road ([#71](https://github.com/jatmn/jatz-distribution/issues/71)) ([2650482](https://github.com/jatmn/jatz-distribution/commit/26504827d208fd0254b841597faee3d9c95969c4))


### Bug Fixes

* cap liquid depot requests at the tank's size ([#74](https://github.com/jatmn/jatz-distribution/issues/74)) ([5c248ca](https://github.com/jatmn/jatz-distribution/commit/5c248cabdaabaf8995969357d218ac9bed77f8ad))
* count pickups already promised against a provider's circuit condition ([#67](https://github.com/jatmn/jatz-distribution/issues/67)) ([82ea6c5](https://github.com/jatmn/jatz-distribution/commit/82ea6c57249f3cbd81148cc88a7efb139fe9a36d))
* give delivering freighters headlights ([#72](https://github.com/jatmn/jatz-distribution/issues/72)) ([bb54422](https://github.com/jatmn/jatz-distribution/commit/bb54422e2a4c7ae11fbfea107f188285322fbf16))
* let blueprint parametrisation change depot requests ([#70](https://github.com/jatmn/jatz-distribution/issues/70)) ([7f35db1](https://github.com/jatmn/jatz-distribution/commit/7f35db12a2a3863faff0cc897a6bd7a9bad34ddf))
* let robots repair freighters, and lose ones killed by a script ([#65](https://github.com/jatmn/jatz-distribution/issues/65)) ([af9e714](https://github.com/jatmn/jatz-distribution/commit/af9e71441d4bc426fb757c523260430a3c572f41))


### CI

* update Pullfrog to v0.1.122 ([#73](https://github.com/jatmn/jatz-distribution/issues/73)) ([7fde38f](https://github.com/jatmn/jatz-distribution/commit/7fde38f2c1d6b2f3ff4618e635592645a8f2c0bc))

## [0.1.3](https://github.com/jatmn/jatz-distribution/compare/v0.1.2...v0.1.3) (2026-11-07)


### Bug Fixes

* keep robot-delivered freighters away from inserters ([#63](https://github.com/jatmn/jatz-distribution/issues/63)) ([a07ecfa](https://github.com/jatmn/jatz-distribution/commit/a07ecfa8522c015b193fe52e10a887ad31d6ee7c))


### CI

* verify portal publication past the portal's CDN cache ([#61](https://github.com/jatmn/jatz-distribution/issues/61)) ([84a4551](https://github.com/jatmn/jatz-distribution/commit/84a45519c6dd80e3a7b5caf1d2ffbd44c7b6e4be))

## [0.1.2](https://github.com/jatmn/jatz-distribution/compare/v0.1.1...v0.1.2) (2026-11-07)


### Features

* let mods declare their items' freighter colors ([#60](https://github.com/jatmn/jatz-distribution/issues/60)) ([77acb6f](https://github.com/jatmn/jatz-distribution/commit/77acb6f87ebe6f9a320e7582113792e976328a0f))


### Bug Fixes

* bring back a depot's settings and freighters when its removal is undone ([#59](https://github.com/jatmn/jatz-distribution/issues/59)) ([bf65413](https://github.com/jatmn/jatz-distribution/commit/bf6541343dbd4f5b9f1d095a23caadf2be478f5f))
* don't crash when a freighter too low on fuel stays home ([#57](https://github.com/jatmn/jatz-distribution/issues/57)) ([eb118d1](https://github.com/jatmn/jatz-distribution/commit/eb118d1ccbc8f35316eb80218f1fc5e29968e88c))

## [0.1.1](https://github.com/jatmn/jatz-distribution/compare/v0.1.0...v0.1.1) (2026-11-06)


### Features

* add a Factorio 2.1 mod thumbnail for the mod browser and portal ([#41](https://github.com/jatmn/jatz-distribution/issues/41)) ([2a3323a](https://github.com/jatmn/jatz-distribution/commit/2a3323ab688759468bfa0fd270fea84e6d1f67df))
* add milestones to the optional Milestones mod ([#43](https://github.com/jatmn/jatz-distribution/issues/43)) ([2aab7d1](https://github.com/jatmn/jatz-distribution/commit/2aab7d17a7e823c25f787b25b4b7a952b9b338b1))
* freighters need fuel and fill up at fuel depots by themselves ([#35](https://github.com/jatmn/jatz-distribution/issues/35)) ([293a193](https://github.com/jatmn/jatz-distribution/commit/293a193facb800ecb086be3c362b27025418b924))
* give every depot, the freighter, road and the monitor a real recipe ([#55](https://github.com/jatmn/jatz-distribution/issues/55)) ([d2ff4e7](https://github.com/jatmn/jatz-distribution/commit/d2ff4e793d28ba9bec3796ed83dfb93c548e0af4))
* let enemies destroy freighters, have freighters run enemies over and pollute ([#33](https://github.com/jatmn/jatz-distribution/issues/33)) ([0a60669](https://github.com/jatmn/jatz-distribution/commit/0a60669b10b3dfbba4df7fa4959adff9aaee09f9))
* let players set the liquid provider and liquid buffer tank sizes ([#27](https://github.com/jatmn/jatz-distribution/issues/27)) ([676e027](https://github.com/jatmn/jatz-distribution/commit/676e027a8ab66b880953945f46cc3d90d4664dcc))
* make freighters pause for one second to load and unload ([#25](https://github.com/jatmn/jatz-distribution/issues/25)) ([fd07ae7](https://github.com/jatmn/jatz-distribution/commit/fd07ae72dee03305a436c8b83e7ce31cf181d9d0))
* make placing freighters as cars a startup setting, off by default ([#38](https://github.com/jatmn/jatz-distribution/issues/38)) ([ff9df22](https://github.com/jatmn/jatz-distribution/commit/ff9df22478e032d247c9136729b754860dc07491))
* mark Transport Drones and its 2.1 forks as incompatible ([#28](https://github.com/jatmn/jatz-distribution/issues/28)) ([e157cec](https://github.com/jatmn/jatz-distribution/commit/e157cec950f95cd5de92ba8fdb4ff4434db095f7))
* paint freighter cargo bays the color of their load ([#29](https://github.com/jatmn/jatz-distribution/issues/29)) ([6d648db](https://github.com/jatmn/jatz-distribution/commit/6d648db19b52a14564a8392b410bd3753207488f))
* show a loaded freighter's cargo icon in alt mode ([#30](https://github.com/jatmn/jatz-distribution/issues/30)) ([c7c1b65](https://github.com/jatmn/jatz-distribution/commit/c7c1b65c8b8b57814b78a9f0f3c15cca8c7baa76))
* switch depots with circuit conditions and read the road network ([#34](https://github.com/jatmn/jatz-distribution/issues/34)) ([e312efc](https://github.com/jatmn/jatz-distribution/commit/e312efc314a8652133d1d696ea06f31e5350d7e3))
* treat Mining Drones' mining depots as item provider depots ([#39](https://github.com/jatmn/jatz-distribution/issues/39)) ([33a078b](https://github.com/jatmn/jatz-distribution/commit/33a078b4b88cfaec59e22c38d0aae631c586eb57))
* unlock the mod by research, with liquid freight, speed and capacity upgrades ([#40](https://github.com/jatmn/jatz-distribution/issues/40)) ([df05b7e](https://github.com/jatmn/jatz-distribution/commit/df05b7ec4d20ac4d5cbe4b0d348b1448f62c8a43))


### Bug Fixes

* allow only belts, pipes and train tracks on road ([#32](https://github.com/jatmn/jatz-distribution/issues/32)) ([3267fc0](https://github.com/jatmn/jatz-distribution/commit/3267fc0fa2276c2e689dbea27ba3641c07175ed9))
* fall back to buffer depots when no provider can supply a request ([#26](https://github.com/jatmn/jatz-distribution/issues/26)) ([a69595d](https://github.com/jatmn/jatz-distribution/commit/a69595d19daece8eb9c443e7a519fa8cef9b03b9))
* index depots by surface and role, and file what freighters bring ([#53](https://github.com/jatmn/jatz-distribution/issues/53)) ([8fda217](https://github.com/jatmn/jatz-distribution/commit/8fda2175142389c0f3857276ebc3b86ed08b18fc))
* let freighters swerve through junctions instead of sliding sideways ([#54](https://github.com/jatmn/jatz-distribution/issues/54)) ([ab64161](https://github.com/jatmn/jatz-distribution/commit/ab641616f23f1942661426b43e638b636a77bfa0))
* make less garbage and fewer engine objects per tick, so collections stall less ([#50](https://github.com/jatmn/jatz-distribution/issues/50)) ([226010f](https://github.com/jatmn/jatz-distribution/commit/226010f780e52ea1810d29d03c23107ab635c7fc))
* make mod setting tooltips easier to read ([#42](https://github.com/jatmn/jatz-distribution/issues/42)) ([d0caa8f](https://github.com/jatmn/jatz-distribution/commit/d0caa8f67ed5aced8e79c8de448ced3aa775b249))
* slow delivering freighters to Transport Drones' default speed ([#31](https://github.com/jatmn/jatz-distribution/issues/31)) ([097a83b](https://github.com/jatmn/jatz-distribution/commit/097a83b92205e2a727688d74af53c8bc0d8eaa20))
* spread depot and freighter checks over the second ([#49](https://github.com/jatmn/jatz-distribution/issues/49)) ([e207e78](https://github.com/jatmn/jatz-distribution/commit/e207e7879cfcb8abc7ee7e5434cd310dd8db558d))


### Documentation

* make the README friendlier for players, with a separate player guide ([#20](https://github.com/jatmn/jatz-distribution/issues/20)) ([0f2174f](https://github.com/jatmn/jatz-distribution/commit/0f2174f64eeb9b7a49d28cfda29cb7b16cec47eb))


### Tests

* benchmark UPS against Transport Drones and require it for mod changes ([#36](https://github.com/jatmn/jatz-distribution/issues/36)) ([9149b1c](https://github.com/jatmn/jatz-distribution/commit/9149b1c6376ee4b061f3745ac466ffe46e59cf77))


### CI

* install Lua without apt and cancel superseded CodeQL scans ([#45](https://github.com/jatmn/jatz-distribution/issues/45)) ([e54e75d](https://github.com/jatmn/jatz-distribution/commit/e54e75d0ce7ee5734cc8be157379c24c983451f0))
* keep the Mod Portal page in portal/ and sync it on release ([#56](https://github.com/jatmn/jatz-distribution/issues/56)) ([32357c6](https://github.com/jatmn/jatz-distribution/commit/32357c60a26166b789f3355d875da054dbe11ee3))
* prepare public development and release automation ([#19](https://github.com/jatmn/jatz-distribution/issues/19)) ([bc576e1](https://github.com/jatmn/jatz-distribution/commit/bc576e1c53c5e9c65cebdf2a21b53fe25c89dff0))
* run CodeQL with the security-and-quality queries ([#44](https://github.com/jatmn/jatz-distribution/issues/44)) ([4c4152a](https://github.com/jatmn/jatz-distribution/commit/4c4152aaa3287d244f9cca581e2f655a8cce597b))
* skip the package check on Release Please's unfinalized commit ([#52](https://github.com/jatmn/jatz-distribution/issues/52)) ([23cded9](https://github.com/jatmn/jatz-distribution/commit/23cded92e05f8c10ebc4a2af8f9ebe6b2fe209b3))
