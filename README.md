![tests](https://github.com/hbaiwan/token-vesting-contract/actions/workflows/test.yml/badge.svg)

# TokenVesting 鈥斺€?ERC20 绾挎€у綊灞烇紙Linear Vesting锛夊悎绾?
鐢?Solidity + Hardhat 3 瀹炵幇鐨勪唬甯佺嚎鎬у綊灞炲悎绾︼細鑰佹澘涓哄憳宸ュ缓绔嬪綊灞炶鍒掑悗锛屼唬甯佸湪**鎮礀鏈燂紙Cliff锛?*缁撴潫鍚庡紑濮嬫寜鏃堕棿**绾挎€цВ閿?*锛屽憳宸ュ彲浠ラ殢鏃舵潵棰嗭紝绱棰嗗彇涓嶄細瓒呰繃宸茶В閿佹暟閲忋€?
## 涓氬姟妯″瀷

```
鑰佹澘 approve 浠ｅ竵 鈫?createVesting(鍛樺伐, 鎬婚噺, 寮€濮嬫椂闂? 鎮礀鏈? 鎬绘椂闀?
                              鈹?                              鈻?                    浠ｅ竵杞叆鍚堢害鎵樼
                              鈹?  鏃堕棿 鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹尖攢鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈻?  0                        cliff                          total
  鈹溾攢鈹€鈹€鈹€ 鍙 0 鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹€鈹も梽鈹€鈹€鈹€鈹€ 绾挎€цВ閿?鈹€鈹€鈹€鈹€鈻衡敎鈹€鈹€鈹€鈹€ 鍏ㄩ儴瑙ｉ攣 鈹€鈹€鈹€鈹€鈹?```

- **鎮礀鏈熶箣鍓?*锛歚vestedAmount = 0`
- **鎮礀鏈熶箣鍚庛€佹€绘椂闀夸箣鍓?*锛歚vestedAmount = 鎬婚噺 脳 (宸茶繃鏃堕棿 / 鎬绘椂闀?`
- **瓒呰繃鎬绘椂闀?*锛歚vestedAmount = 鎬婚噺`
- **鍙鍙?*锛歚claimableAmount = vestedAmount - 宸查鍙朻

## 鍚堢害鎺ュ彛

| 鍑芥暟 | 璇存槑 |
| --- | --- |
| `constructor(IERC20 token_)` | 缁戝畾琚攣浠撶殑 ERC20锛宍owner = msg.sender` |
| `createVesting(beneficiary, amount, startTime, cliffDuration, totalDuration)` | 浠?owner锛涗粠 owner 鎷夊彇浠ｅ竵杩涘悎绾︼紝寤虹珛璁″垝 |
| `vestedAmount(beneficiary)` | 褰撳墠宸茶В閿佹暟閲忥紙view锛?|
| `claimableAmount(beneficiary)` | 褰撳墠鍙鍙栨暟閲忥紙view锛?|
| `claim()` | 鍛樺伐棰嗗彇宸茶В閿侀儴鍒嗭紝鍙娆¤皟鐢?|
| `contractBalance()` | 鍚堢害鎵樼鐨勪唬甯佷綑棰濓紝渚夸簬瀵硅处 |

## 瀹夊叏璁捐

1. **CEI 闃查噸鍏?*锛歚claim()` 鍏堟妸 `claimedAmount` 璁拌处锛屽啀璋冪敤 `safeTransfer`锛屽嵆浣夸唬甯佸甫鍥炶皟涔熸棤娉曢噸澶嶉鍙栥€?2. **SafeERC20**锛氬吋瀹逛笉杩斿洖 bool / 杩斿洖 false 鐨勯潪鏍囧噯 ERC20銆?3. **鑷畾涔夐敊璇?*锛歚NotOwner` / `InvalidAmount` / `InvalidDuration` / `ScheduleAlreadyExists` / `NothingToClaim` / `ZeroAddress`锛屾瘮 require 瀛楃涓叉洿鐪?Gas 涓斾究浜庡墠绔尯鍒嗐€?4. **immutable token**锛氫唬甯佸湴鍧€閮ㄧ讲鍚庝笉鍙敼锛岄伩鍏?owner 鎹㈠竵鎺忕┖銆?5. **鍙傛暟鏍￠獙**锛氬彈鐩婁汉闈為浂鍦板潃銆佹暟閲?> 0銆乣cliffDuration <= totalDuration`銆佸悓涓€鍙楃泭浜轰笉鍙噸澶嶅缓璁″垝锛堥伩鍏嶆棫璁″垝琚鐩栧悗浠ｅ竵閿佹锛夈€?
## 娴嬭瘯

```bash
npm install
npx hardhat test
```

瑕嗙洊鍦烘櫙锛?
- 鍒涘缓璁″垝锛氭甯稿垱寤恒€佷簨浠躲€佷唬甯佸叆閲戙€侀潪 owner 鎷掔粷銆侀噸澶嶅垱寤烘嫆缁濄€佹偓宕栨湡澶т簬鎬绘椂闀挎嫆缁濄€佹暟閲忎负 0 鎷掔粷
- 褰掑睘璁＄畻锛氭偓宕栨湡鍐呬负 0銆佷腑閫旂嚎鎬с€佸埌鏈熷叏瑙ｉ攣銆佹棤璁″垝鏌ヨ涓?0
- 棰嗗彇锛氭偓宕栨湡鍐呮嫆缁濄€佷腑閫旈鍙栥€佸悓涓€鏃剁偣閲嶅棰嗗彇鎷掔粷銆佸埌鏈熼瀹屻€佺疮璁′笉瓒呰繃鎬婚噺銆佸悎绾︿綑棰濆綊闆?- 鍒濆鍖栵細闆跺湴鍧€鎷掔粷銆乷wner/token 姝ｇ‘

## 鐩綍

```
contracts/
  TokenVesting.sol   褰掑睘鍚堢害
  MockERC20.sol      娴嬭瘯鐢?ERC20
test/
  TokenVesting.test.ts
hardhat.config.ts
```

## 鍚庣画鍙墿灞?
- `revoke(address)`锛氳€佹澘鎾ら攢鏈В閿侀儴鍒嗭紙宸茶В閿佷粛褰掑憳宸ワ級
- 鍚屼竴鍙楃泭浜烘敮鎸佸涓鍒掞紙鏁扮粍 + scheduleId锛?- 鍙楃泭浜哄彲杞Щ/鎷嗗垎璁″垝锛圗RC721 鍖栵級
- 鐢?Foundry 琛?fuzz / invariant 娴嬭瘯
