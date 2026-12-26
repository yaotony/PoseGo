# 示範照構圖審核（#68）

日期：2026-12-26。依 #66 的構圖指南逐張檢查 `assets/poses/*.png`，由 AI 看圖判定，檢查項：

1. 景別
2. 切關節
3. 腳下留白
4. 水平線
5. 頭頂長東西
6. 姿勢不符
7. 畫面瑕疵

第一輪結果：169 張，通過 153，不通過 16。不通過的圖以更新後的提示詞（`assets/poses/tool/gen_missing_photos.py --redo`）重產，最多三輪，最終 16 張全部通過（見文末）。舊圖留在 `assets/poses/_replaced/`（不入版控）。

另一批補齊的 151 張缺圖（commit 5900c17，舊提示詞）在第二批審核（#73，見文末）。

## 不通過

| slug | 姿勢 | 景別 | 問題 |
|---|---|---|---|
| beach-board-prone | 衝浪板趴姿 | full | 4：海平線剛好橫過臉部中段（眼鼻高度），與頭部重疊 |
| beach-coconut-sip | 椰子啜飲 | half | 4：海平線約在脖子／肩線高度，穿過頸部 |
| beach-footprints | 回看腳印 | full | 4：海平線約在下巴／脖子高度，剛好切過頸部 |
| beach-hug-hat | 抱帽淺笑 | half | 4：海平線正好落在下巴／頸部高度，略切過頸部 |
| beach-kneel-sunset | 跪坐看夕陽 | full | 4：海平線切過下巴到脖子位置 |
| beach-palm-lean | 椰樹倚靠 | full | 5：椰子樹幹從頭部正後方向上穿出頭頂 |
| beach-sand-heart | 沙上畫心 | full | 4：海平線剛好落在下巴／脖子位置 |
| beach-shell-palm | 掌心貝殼 | half | 4：海平線剛好橫過臉部（眼睛至臉頰高度）；2：下緣切在大腿接近膝蓋處 |
| beach-sit-knees | 海邊抱膝 | full | 4：海平線剛好橫穿頭部／眼睛高度 |
| beach-sunglasses-up | 推起墨鏡 | half | 2：畫面下緣約切在膝蓋；4：海平線剛好切過下巴/脖子高度 |
| beach-towel-cross-legs | 毛巾盤坐 | full | 4：海平線橫過頭部（臉部高度） |
| beach-umbrella-sit | 傘下屈膝坐 | full | 4：海平線切過臉頰到下巴／脖子高度 |
| garden-flower-crown | 戴上花圈 | half | 2：畫面下緣剛好切在膝蓋附近（裙擺下僅露出小腿上端） |
| garden-tree-picnic | 樹蔭野餐 | full | 5：粗樹幹緊貼頭部右後方並向上穿出頭頂（姿勢要求靠樹，但構圖上樹幹與頭重疊） |
| mountain-peak-jump | 山頂跳躍 | full | 3：腳底到畫面下緣約佔畫面高度37%，下方留白過大 |
| mountain-water-break | 補水小歇 | half | 2：畫面下緣切在膝蓋附近 |

## 通過

| slug | 姿勢 | 景別 | 畫面 |
|---|---|---|---|
| beach-back-sit | 背影望海 | full | 背對坐在沙灘，草帽到雙腳完整入鏡，海平線在帽子後方未切頭頸 |
| beach-bag-swing | 甩包轉身 | full | 海邊轉身拎藤包，全身入鏡，腳下留白適中 |
| beach-cap-backward | 反戴棒球帽 | half | 男子雙手反戴帽，腰到大腿中段入鏡，海平線在手臂高度 |
| beach-guitar-sit | 沙灘彈吉他 | half | 盤腿坐沙灘抱吉他，頭到腳完整，上方留白多 |
| beach-hands-hips | 叉腰望海 | full | 背對鏡頭站在浪邊，頭到腳完整，腳下留白約 8% |
| beach-hat-hold | 壓帽望海 | full | 側身站沙灘壓帽簷，全身含赤腳完整，海平線落在肩膀附近，腳下留白約6% |
| beach-jump-tuck | 沙灘跳躍 | full | 男子跳起雙手上舉，全身完整，下方沙地略多但可接受 |
| beach-kick-splash | 淺浪踢水花 | full | 男子淺浪中踢水，全身入鏡，腳底下方留白約兩成 |
| beach-lie-back | 仰躺看天 | full | 男子仰躺海灘巾雙手枕腦後屈一膝，全身入鏡，海平線在遠處 |
| beach-lie-towel | 側躺沙灘 | full | 側躺毛巾上，頭與雙腳完整入鏡 |
| beach-lifeguard-lean | 救生台倚靠 | full | 靠救生員木柱雙臂交叉，全身完整，木柱在頭側非正後方 |
| beach-look-back | 海邊回眸 | full | 背對回眸撥頭髮，全身含白鞋入鏡，海平線在腰上方，未切頸 |
| beach-pick-shell | 蹲撿貝殼 | full | 男子彎腰撿貝殼，全身含雙腳入鏡，海平線落在肩頸後方 |
| beach-pier-sit | 碼頭坐姿 | full | 女子坐木棧道邊，腳垂下，全身入鏡，海平線在肩高 |
| beach-rock-sit | 礁石遠眺 | full | 坐礁石全身入鏡，腳到下緣留白小，海平線在肩線上方 |
| beach-scarf-fly | 絲巾飛揚 | half | 腰部以上、雙手舉絲巾，海平線在肩膀高度 |
| beach-shirt-wind | 襯衫迎風 | half | 半身到大腿中段，雙手插口袋側臉迎風，地平線在手肘附近未切頸 |
| beach-shore-run | 浪邊奔跑 | full | 浪花線上小跑回頭笑，全身入鏡，海平線在肩上方 |
| beach-shore-stride | 浪線大步走 | full | 男子沿浪線行走，全身入鏡，海平線在胸口後方 |
| beach-skip-stone | 浪邊打水漂 | full | 側身彎腰打水漂，頭到腳完整，海平線在頭下方 |
| beach-squat-look | 海邊蹲看鏡頭 | full | 男子單膝跪蹲浪邊手肘靠膝微笑，全身入鏡 |
| beach-sunset-stretch | 夕陽伸展 | half | 側面雙手上舉交握，裁在大腿上段，海平線在胸口高度 |
| beach-surfboard-stand | 扶衝浪板 | full | 全身站沙灘一手扶衝浪板，雙腳交叉赤腳完整，腳下留白約12% |
| beach-tiptoe-stretch | 踮腳伸懶腰 | full | 踮腳雙手上舉伸展，頭手腳完整，海平線在胸口以下 |
| beach-towel-shoulder | 披毛巾走 | full | 男子肩披毛巾走來，全身入鏡，海平線在胸口以上、頸部以下 |
| beach-walk-away | 海邊背影走 | full | 男子背對鏡頭走向海，一手插口袋一手拎拖鞋，全身入鏡 |
| beach-wave-skirt-lift | 提裙踏浪 | full | 站在淺浪中提裙，全身入鏡，腳下留白適中 |
| beach-wind-hair | 迎風撥髮 | half | 雙手撥髮閉眼微笑，裁在大腿中下段（接近膝上，勉強可接受），海平線在肩高 |
| cafe-chin-rest | 托腮看書 | half | 坐桌前托腮看鏡頭，胸部以上入鏡，桌上有書與咖啡 |
| cafe-cup-window | 窗邊捧杯 | half | 窗邊捧咖啡，裁在大腿，看向窗外 |
| cafe-door-lean | 門邊倚靠 | full | 男子斜靠咖啡廳門框拿外帶杯，全身完整，鞋底貼近下緣但未切 |
| cafe-hair-tuck | 撥髮側站 | half | 女子側身撥髮、一手插口袋，腰部以上到大腿入鏡 |
| city-alley-back | 小巷背影 | full | 背對走入小巷全身，腳在畫面內 |
| city-alley-crouch | 小巷蹲坐 | full | 男子巷弄中蹲姿手指交扣看鏡頭，全身入鏡 |
| city-bags-shoulder | 提袋停步 | full | 百貨門口全身，購物袋在肩旁 |
| city-bench-book | 長椅看書 | full | 坐長椅翹腳看書托腮，全身完整 |
| city-beret-corner | 扶帽街角 | half | 街角站立，一手扶貝雷帽一手拉大衣領，裁在小腿上段（比半身更長但可接受） |
| city-bus-stop | 公車亭等候 | full | 公車亭旁看手錶，全身入鏡，腳下留白約10% |
| city-cap-down | 壓帽低頭 | half | 男子壓帽簷、飛行夾克，約大腿以上入鏡 |
| city-coat-spin | 大衣轉身 | full | 女子大衣飛揚笑看鏡頭，全身入鏡，靴底離下緣較近但完整 |
| city-coffee-sidewalk | 人行道咖啡 | full | 拿咖啡走來全身，腳下留白約6% |
| city-crosswalk-stride | 斑馬線大步 | full | 男子斑馬線大步走看前方，全身入鏡，腳下留白小 |
| city-curb-step | 跨上人行道 | full | 一腳踏上路緣全身入鏡，低頭看腳 |
| city-flower-stall | 花攤蹲看 | full | 蹲在花攤前聞花，頭到鞋完整 |
| city-glass-reflection | 玻璃倒影 | half | 側身站玻璃窗前撥頭髮，倒影同框，裁在大腿到膝上 |
| city-guardrail-phone | 倚欄看手機 | full | 靠護欄低頭看手機，全身入鏡，電線桿不在頭後 |
| city-hood-up | 拉起帽兜 | half | 男子雙手拉帽兜，塗鴉牆背景，約大腿以上入鏡 |
| city-jacket-shoulder | 外套搭肩 | full | 男子勾外套站玻璃大樓前，全身入鏡 |
| city-lean-pole | 斜倚路燈 | full | 倚路燈柱全身，腳完整 |
| city-mural-foot | 塗鴉牆倚背 | full | 女子背靠塗鴉牆一腳踩牆，全身入鏡 |
| city-neon-glance | 霓虹側臉 | half | 夜晚霓虹街頭，腰部以上側身回看 |
| city-newsstand | 書報攤讀報 | full | 站報攤前報紙遮半臉，頭到鞋完整，腳下留白約 5% |
| city-night-bokeh | 捧頰夜景 | half | 夜晚街燈前雙手捧臉，裁在小腿上段，路燈桿在頭右側未直穿頭頂 |
| city-night-walk | 夜街漫步 | full | 夜晚霓虹街走來，全身入鏡 |
| city-old-sign | 老店招牌下 | full | 男子倚柱插褲袋側望，全身完整，招牌在上方 |
| city-overpass-rail | 天橋扶欄 | full | 女子倚天橋欄杆回頭，全身入鏡，背景路燈在左側不對頭 |
| city-phone-call | 街頭講電話 | half | 半身到大腿講電話，手拿太陽眼鏡 |
| city-planter-sit | 花台邊坐 | full | 男子坐花台邊手拿汽水罐笑，全身入鏡 |
| city-platform-wait | 地鐵月台候車 | full | 月台黃線後全身，拿咖啡插口袋望向列車 |
| city-rooftop-sit | 頂樓坐望 | full | 坐頂樓木平台托腮，一腳屈一腳伸，雙腳入鏡 |
| city-rooftop-wind | 頂樓吹風 | half | 頂樓欄杆內側手壓頭髮望天際線，裁在大腿，欄杆未切頸 |
| city-shop-window | 櫥窗凝望 | full | 櫥窗前手觸玻璃拎購物袋，全身入鏡 |
| city-sneaker-tie | 階梯綁鞋帶 | full | 男子單腳踩階梯綁鞋帶並看鏡頭，全身完整 |
| city-steps-recline | 階梯斜坐 | full | 男子斜坐階梯手肘後撐、雙腿伸長，全身入鏡，後方電桿偏右不直穿頭頂 |
| city-steps-tote | 街梯坐姿 | full | 坐階梯全身，抱帆布包，腳完整 |
| city-street-jump | 街頭跳躍 | full | 男子步行街跳起抓外套下擺笑，全身入鏡 |
| city-subway-exit | 地鐵出口 | full | 地鐵出口階梯全身，扶扶手拿手機 |
| city-taxi-wave | 揮手招車 | full | 站人行道舉手招車手提公事包，手到鞋完整，路燈桿在頭左側未穿頭 |
| city-tie-adjust | 整理領帶 | half | 西裝整理領帶，裁在大腿中段，背景玻璃帷幕，樹幹在左側未穿頭頂 |
| city-watch-check | 抬腕看錶 | half | 街頭抬手看錶，裁在大腿上方，腰部以上完整 |
| garden-arch-stand | 拱門站姿 | full | 男子站於玫瑰拱門正中，全身完整，腳下略多地面但在可接受範圍 |
| garden-arch-walk | 花拱門下 | full | 女子穿粉裙過玫瑰拱門回頭，全身入鏡 |
| garden-basket-carry | 挽著花籃 | full | 站小徑拎花籃，全身入鏡 |
| garden-bench-relax | 長椅放鬆 | full | 男子坐長椅雙臂攤開翹腳笑，全身入鏡 |
| garden-bench-side | 長椅側坐 | full | 白色長椅側坐全身，拿花看鏡頭 |
| garden-bike-flowers | 牽車賞花 | full | 牽花籃腳踏車走在小徑，全身完整 |
| garden-fence-chin | 白籬倚靠 | full | 倚白柵欄雙手疊放下巴靠手背，全身含鞋完整，腳下留白約6% |
| garden-flower-offer | 遞出花束 | half | 男子遞花束，約大腿以上入鏡 |
| garden-fountain-edge | 噴泉邊坐 | full | 女子坐噴泉石邊撥水，全身入鏡 |
| garden-gazebo-pillar | 涼亭倚柱 | full | 倚涼亭柱抱臂，全身入鏡 |
| garden-grass-prone | 草地趴躺 | full | 女子趴草地雙手托下巴雙腳後翹，全身入鏡 |
| garden-greenhouse | 溫室望窗 | half | 溫室中腰部以上，手扶葉片側看窗外 |
| garden-hat-tip | 脫帽致意 | half | 半身持草帽於胸前微笑，裁在大腿上段 |
| garden-hedge-peek | 樹籬探頭 | half | 彎身雙手搭樹籬頂笑看鏡頭，裁在大腿到膝附近（被樹籬遮擋），略偏站在樹籬側邊而非後方探頭，尚可接受 |
| garden-koi-pond | 池邊餵魚 | full | 蹲在池畔餵錦鯉，全身入鏡 |
| garden-lawn-recline | 草地後仰 | full | 男子坐草地雙手後撐仰頭閉眼，全身入鏡，左腳鞋近左緣但完整 |
| garden-parasol-walk | 陽傘漫步 | full | 女子撐蕾絲傘回眸，全身入鏡 |
| garden-path-back | 小徑背影 | full | 背對走石板路全身，手在身後 |
| garden-path-hands-pocket | 小徑漫步 | full | 男子雙手插口袋走花園小徑側臉看花，全身入鏡 |
| garden-petal-toss | 拋撒花瓣 | half | 腰部以上拋花瓣，抬頭笑 |
| garden-skirt-spread | 坐地展裙 | full | 跪坐草地展開裙擺，全身完整 |
| garden-smell-flower | 俯身聞花 | half | 彎腰聞玫瑰閉眼微笑，裁在大腿下段近膝上方，頭手完整 |
| garden-stepping-stones | 踏石跳步 | full | 踏腳石上跨步，全身入鏡，腳下留白約18% |
| garden-sunflower-peek | 花後半遮 | half | 女子以向日葵遮半臉，約大腿中段以上入鏡 |
| garden-swing-sit | 鞦韆輕盪 | full | 女子坐鞦韆握繩仰頭笑，雙腳前伸，全身入鏡 |
| garden-tea-pour | 野餐倒茶 | half | 坐野餐布倒茶，半身入鏡 |
| garden-tree-read | 樹下閱讀 | full | 坐樹根倚樹幹翹腳看書，全身入鏡 |
| garden-trowel | 園藝鏟土 | full | 蹲在花圃用小鏟翻土，戴手套草帽，全身完整 |
| garden-twirl | 花園轉圈 | full | 草地轉圈裙擺飛起，全身含涼鞋完整，腳下留白約10% |
| garden-watering-can | 提壺澆花 | full | 提澆水壺澆花，全身入鏡 |
| garden-wisteria-reach | 伸手觸花 | full | 女子伸手碰紫藤花、另手提裙，全身完整 |
| indoor-doorframe | 門框倚站 | full | 男子斜靠門框雙手插口袋側臉，全身入鏡 |
| indoor-sofa-curl | 沙發蜷坐 | full | 蜷坐沙發抱抱枕，全身入鏡 |
| indoor-stair-sit | 樓梯坐姿 | full | 男子坐樓梯手肘靠膝雙手交扣看鏡頭，全身入鏡 |
| indoor-window-light | 窗光側臉 | half | 窗邊站姿，大腿上方入鏡，手扶窗框 |
| landmark-arms-cross | 雙手環胸 | full | 雙手環胸站在大教堂前，全身完整，腳下留白約 4% |
| landmark-back-look | 地標回望 | full | 背對101回頭微笑並指向地標，全身含白鞋入鏡，鞋底離下緣約3%但未被切 |
| landmark-jump | 地標跳躍 | full | 廟前跳起雙手舉高，全身入鏡 |
| landmark-step-up | 踏階回頭 | full | 男子一腳踏階回頭，全身完整，背景為石造建築 |
| mountain-arms-wide | 山頂張開雙臂 | full | 女子在步道張開雙臂，全身入鏡；人面向山景而非背對，與描述略有出入但可接受 |
| mountain-beanie-breath | 毛帽呵氣 | half | 半身到大腿，雙手拉毛帽 |
| mountain-bench-thermos | 長椅小歇 | full | 女子坐木長椅雙手握保溫瓶側臉看山，全身入鏡 |
| mountain-binoculars | 望遠鏡觀景 | half | 腰部以上舉望遠鏡，背景山脊 |
| mountain-boot-tie | 綁登山鞋帶 | full | 單膝跪地綁鞋帶，背包在旁，全身完整 |
| mountain-camera-shoot | 拿相機拍山 | half | 毛帽格紋襯衫雙手舉相機側臉，裁在大腿中段，木樁在身側未穿頭頂 |
| mountain-camp-coffee | 營地手沖 | full | 蹲在小爐前手沖咖啡，全身入鏡 |
| mountain-cloud-meditate | 雲海盤坐 | full | 女子盤腿閉眼坐觀景台，雲海背景，全身含鞋入鏡 |
| mountain-deck-sit | 平台坐望 | full | 男子背對相機坐觀景台，盤腿，全身入鏡 |
| mountain-grass-lie | 草坡仰躺 | full | 仰躺草坡，全身入鏡 |
| mountain-hammock | 林間吊床 | full | 男子躺低吊床雙手枕腦後一腳垂出，全身入鏡 |
| mountain-log-rest | 倒木歇腳 | full | 坐倒木上握水壺，全身入鏡 |
| mountain-map-read | 研究地圖 | half | 半身持地圖看鏡頭，裁在大腿上段 |
| mountain-pack-seat | 背包當椅 | full | 坐背包上翹腳握保溫杯笑看鏡頭，全身含登山鞋完整 |
| mountain-point-far | 指向遠方 | full | 男子指向遠山、手扶背包肩帶，全身完整 |
| mountain-pole-backlit | 舉杖逆光 | full | 男子山稜上舉登山杖指天，全身入鏡，非純剪影但為逆光 |
| mountain-pole-rest | 拄杖遠望 | full | 拄登山杖站立，全身入鏡 |
| mountain-pole-stride | 登山杖跨步 | full | 女子持雙登山杖石階跨步，全身入鏡 |
| mountain-rail-lean | 觀景台扶欄 | full | 背對鏡頭扶木欄杆望雲海，全身入鏡 |
| mountain-ridge-walk | 稜線漫步 | full | 側身走在山稜步道手握背包肩帶，全身完整 |
| mountain-rock-squat | 岩上蹲望 | full | 蹲在岩石上雙手交握看遠方，全身含鞋完整，下方為岩石無空地面 |
| mountain-rock-wall | 靠岩望天 | full | 背靠岩壁屈膝抬頭望天，全身入鏡 |
| mountain-scarf-wind | 圍巾迎風 | half | 女子雙手拉圍巾、髮絲飄動，約膝上入鏡 |
| mountain-sign-thumb | 路標比讚 | full | 女子扶木路標比讚，全身入鏡 |
| mountain-sit-rock | 岩石坐姿 | full | 坐大石頭一腳伸直一腳曲，全身入鏡 |
| mountain-steps-turn | 石階回眸 | full | 女子紅外套石階上回頭一手扶登山杖，全身入鏡 |
| mountain-strap-pull | 調背包帶 | half | 腰部以上拉背包肩帶抬頭看山 |
| mountain-stream-stones | 溪石踏步 | full | 在溪中大石上張臂平衡低頭，全身完整 |
| mountain-summit-beanie | 舉帽登頂 | full | 三角點旁一手高舉毛帽一手扠腰，全身含登山鞋完整，帽與手在畫面內 |
| mountain-sun-shade | 遮陽遠望 | half | 手遮額前眺望，裁在大腿上方，腰部以上完整 |
| mountain-sunrise-heart | 日出比心 | half | 女子胸前比愛心望日出，約大腿以上入鏡 |
| mountain-tent-mug | 帳篷捧杯 | full | 女子坐帳篷口盤腿捧杯吹氣，全身入鏡 |
| mountain-tent-yawn | 帳篷前伸展 | full | 帳篷前伸懶腰，全身入鏡 |
| mountain-trail-run | 越野小跑 | full | 男子泥土步道小跑，全身入鏡 |
| mountain-trail-walk | 步道回頭 | full | 步道上走路回頭看鏡頭，全身入鏡 |
| mountain-tree-lean | 倚樹休息 | full | 倚樹抱胸，頭靠樹幹，全身完整 |
| mountain-viewpoint-back | 背影看山 | full | 背對站觀景台欄杆前雙手扶欄，全身含鞋完整，腳下留白約6% |
| mountain-wildflower | 蹲看野花 | full | 女子蹲著手持小花微笑，全身含鞋入鏡 |
| other-bike-lean | 腳踏車倚靠 | full | 女子站腳踏車旁一手扶把一腳踏踏板，全身入鏡 |
| other-skateboard | 滑板腋下 | full | 夾滑板站立，全身入鏡，腳下留白小 |
| other-sunset-silhouette | 夕陽剪影 | full | 男子河堤夕陽下側身望遠方呈暗色剪影，全身入鏡 |
| other-umbrella | 撐傘低頭 | full | 撐傘低頭微笑，雨後街道全身入鏡 |
| street-walk-turn | 街頭回頭走 | full | 走在老街回頭微笑手拿小包，全身完整 |
| wall-arms-up | 靠牆張手 | full | 背靠黃牆雙手向上呈V，全身含白鞋完整，雙手也在畫面內 |

## 第一輪重產後複審

依指南提示詞重產 16 張後再審一次：16 張，通過 10，不通過 6。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| beach-board-prone | 通過 | 男子趴在衝浪板上雙手撐起，雙腳翹起，頭腳完整，海平線在頭上方 |
| beach-coconut-sip | 不通過 | 1：近乎特寫，只到胸口，腰部未入鏡；2：雙手前臂被下緣切掉 |
| beach-footprints | 不通過 | 4：海平線剛好切過脖子與肩膀高度 |
| beach-hug-hat | 不通過 | 4：海平線落在下巴／脖子高度，緊貼頭部後方 |
| beach-kneel-sunset | 不通過 | 4：海平線落在下巴／脖子高度，切過頭頸 |
| beach-palm-lean | 通過 | 女子背靠椰子樹站立，一腳貼樹，頭腳完整，樹幹在頭側未穿出頭頂 |
| beach-sand-heart | 通過 | 女子蹲著在濕沙畫愛心，抬頭笑，頭腳完整，腳下留白約兩成 |
| beach-shell-palm | 通過 | 女子穿條紋針織衫捧貝殼低頭微笑，下緣約在腰部，背景大海 |
| beach-sit-knees | 通過 | 女子坐沙灘抱膝，下巴靠膝望海，光腳入鏡，海平線在頭頂上方 |
| beach-sunglasses-up | 通過 | 男子一手推墨鏡到頭頂、一手拿冰飲，微笑看鏡頭，下緣在大腿 |
| beach-towel-cross-legs | 不通過 | 4：海平線落在脖子／下巴高度，緊貼頭部後方 |
| beach-umbrella-sit | 通過 | 男子坐沙灘屈膝、手肘放膝雙手交握，上方有遮陽傘，頭腳完整 |
| garden-flower-crown | 不通過 | 2：右臂在右緣被切斷，手肘接近畫面邊緣 |
| garden-tree-picnic | 通過 | 女子坐野餐布背靠樹幹，手拿書看鏡頭，頭腳完整 |
| mountain-peak-jump | 通過 | 女子在山頂跳起雙手握拳舉高，雙腳後踢，大笑，頭腳完整 |
| mountain-water-break | 通過 | 女子仰頭喝水、另一手扠腰，下緣在胯部以下，山景背景 |

## 第二輪重產後複審

海邊場景加「相機低於肩膀、海平線避開臉與脖子」後重產仍不通過的 6 張：6 張，通過 3，不通過 3。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| beach-coconut-sip | 不通過 | 海平線落在嘴巴到下巴高度，橫切過臉部兩側（水平線切臉） |
| beach-footprints | 通過 | 全身淡粉長洋裝女子赤腳站沙灘，回頭看身後腳印，雙手拉裙襬，海平線在肩線下方 |
| beach-hug-hat | 通過 | 坐在沙灘半身抱草帽淺笑，海平線在肩線，未切臉頸 |
| beach-kneel-sunset | 通過 | 全身跪坐沙灘，手放大腿，側臉望夕陽，海平線在胸口高度 |
| beach-towel-cross-legs | 不通過 | 海平線貼在下巴/嘴部高度，穿過臉部後方 |
| garden-flower-crown | 不通過 | 左手肘剛好被畫面左緣切掉 |

## 第三輪重產後複審

同一提示詞再重產第二輪仍不通過的 3 張（由主審看圖判定）：3 張，通過 3，不通過 0。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| beach-coconut-sip | 通過 | 半身、人在右三分之一，海平線在胸口以下，下緣切在大腿上段 |
| beach-towel-cross-legs | 通過 | 全身盤坐、腳靠近下緣，海平線落在肩線（邊緣案例，未切臉與脖子） |
| garden-flower-crown | 通過 | 半身、雙臂與手肘完整在畫面內，下緣切在腰以下 |

# 第二批：151 張舊提示詞補圖（#73）

日期：2026-12-26。依 #66 的構圖指南逐張檢查 `assets/poses/*.png`，由 AI 看圖判定，檢查項：

1. 景別
2. 切關節
3. 腳下留白
4. 水平線
5. 頭頂長東西
6. 姿勢不符
7. 畫面瑕疵

結果：151 張，通過 140，不通過 11。不通過的圖以更新後的提示詞（`assets/poses/tool/gen_missing_photos.py --redo`）重產，三輪後 10 張通過、1 張保留（見下）。舊圖留在 `assets/poses/_replaced/`（不入版控）。

注意：2026-12-25 另一批補齊的 151 張缺圖（commit 5900c17）是用舊提示詞產的，尚未依指南審核，另開 issue 處理。

## 不通過

| slug | 姿勢 | 景別 | 問題 |
|---|---|---|---|
| cafe-balcony-rail | 露台扶欄 | full | 5：電線桿從頭部正後方直立穿出頭頂 |
| cafe-laptop-arms | 筆電沉思 | full | 5：頭頂正上方窗外有細長電線桿／路燈桿直立穿出 |
| cafe-sketchbook | 窗邊素描 | full | 1：右腳鞋子被下緣切掉；2：腳部貼邊被裁切 |
| cafe-window-bar | 窗邊吧台 | full | 5：頭部左側窗外路燈桿貼著頭頂直立向上穿出 |
| cafe-window-silhouette | 窗前剪影 | half | 6：姿勢要求逆光柔和剪影，實際為順光、可清楚見臉部細節，且非背對窗戶 |
| landmark-scarf-side | 圍巾側臉 | half | 4：遠岸地平線/天際線約在下巴與頸部高度橫過臉側與圍巾，貼著下巴 |
| other-haystack | 稻草堆旁 | full | 1：全身照右腳靴子被畫面右緣切掉，雙腳不完整 |
| other-kite | 拉線放風箏 | full | 4：遠方地平線／丘陵線落在人物下巴與脖子高度，貼著下巴 |
| other-maple-lean | 楓樹倚靠 | full | 5：粗樹幹緊貼在頭部正後方、穿出頭頂 |
| other-snow-footprints | 雪地腳印 | full | 4：雪地地平線與樹線正好切過臉部下緣/下巴與頸部；3：腳底到下緣約佔畫面高度19%，接近上限但尚可（僅供參考） |
| other-train-window | 車窗望外 | full | 6：描述為頭輕靠車窗，畫面中頭部直立、未靠窗，離窗約一個頭寬 |

## 通過

| slug | 姿勢 | 景別 | 畫面 |
|---|---|---|---|
| cafe-barista-watch | 吧台看沖煮 | half | 半身坐吧台雙手托腮看手沖，右側有咖啡師的手 |
| cafe-beans-smell | 捧咖啡豆 | half | 男子閉眼雙手捧咖啡豆袋聞香，背景咖啡機，腰上入鏡 |
| cafe-bench-outside | 店外長凳 | full | 男子坐木長凳雙手握外帶杯，全身入鏡，腳下留白適中 |
| cafe-bike-stop | 停車買咖啡 | full | 扶腳踏車拿外帶杯的男生，全身入鏡 |
| cafe-books-hug | 抱書站立 | full | 書牆前雙手抱書、微笑，全身含雙腳入鏡 |
| cafe-booth-phone | 滑手機等餐 | full | 男子坐沙發翹腳滑手機，全身含雙腳入鏡 |
| cafe-cake-bite | 甜點一口 | half | 咖啡廳女子叉蛋糕微笑看鏡頭 |
| cafe-chalkboard | 看黑板菜單 | full | 男子托下巴看黑板菜單，全身入鏡 |
| cafe-counter-lean | 吧台倚靠 | full | 全身側靠吧台拿杯子看鏡頭 |
| cafe-croissant-peace | 可頌比耶 | half | 女子持可頌貼臉、另一手比V，條紋針織，胸部以上入鏡 |
| cafe-cup-toast | 舉杯敬鏡頭 | half | 男子坐桌前舉杯微笑，半身含桌面 |
| cafe-door-push | 推門而入 | full | 推玻璃門回頭微笑的女生，全身入鏡 |
| cafe-doorstep-sit | 門階小坐 | full | 坐咖啡廳門口階梯，手拿杯，全身入鏡 |
| cafe-espresso-stand | 站飲濃縮 | half | 西裝男站吧台端濃縮咖啡，大腿以上半身，側臉看窗外 |
| cafe-headphones | 窗邊戴耳機 | full | 窗邊男子扶耳機閉眼，全身入鏡 |
| cafe-journal-write | 手帳書寫 | full | 女子坐窗邊低頭寫手帳，鞋尖貼近下緣但完整 |
| cafe-laptop-think | 筆電工作 | full | 女子坐木桌前用筆電，抬頭望窗外，全身含雙腳入鏡 |
| cafe-latte-shot | 俯拍拉花 | half | 女子手持手機俯拍拿鐵，桌上有甜點，半身 |
| cafe-menu-peek | 翻看菜單 | half | 女生雙手拿菜單舉到下巴，半身 |
| cafe-paper-rattan | 藤椅看報 | full | 藤椅翹腳，報紙放低，手拿咖啡，全身入鏡 |
| cafe-plant-wall | 綠植角落 | full | 女子站植物牆前雙手背後，全身含涼鞋，腳下留白小 |
| cafe-pour-over | 手沖示範 | half | 吧台後男子低頭手沖，腰部以上 |
| cafe-sofa-corner | 角落沙發 | full | 全身盤腿坐沙發捧杯吹咖啡 |
| cafe-stairs-turn | 店內樓梯 | full | 女子站木樓梯扶扶手，轉身微笑看鏡頭，全身入鏡 |
| cafe-stool-elbows | 高腳椅轉身 | full | 男子坐高腳椅手肘靠吧台，腳踩橫桿，全身入鏡 |
| cafe-stool-sit | 高腳椅坐 | full | 坐吧台高腳椅捧杯的女生，雙腳完整 |
| cafe-takeaway-sip | 外帶出門 | full | 走出門口喝外帶杯，全身入鏡 |
| cafe-terrace-seat | 露天座位 | full | 女子坐露天座翹腳拿咖啡，全身含短靴 |
| cafe-tray-carry | 端盤找座位 | full | 男子端托盤走向鏡頭微笑，全身入鏡 |
| cafe-walk-past | 拿杯走過 | full | 男子拿外帶杯走過店面，全身入鏡 |
| cafe-window-outside | 窗外望入 | full | 女子站窗外手扶玻璃望店內，駝色大衣，全身入鏡 |
| garden-coin-toss | 噴泉丟硬幣 | half | 噴泉前越肩丟硬幣的男生，半身至腰 |
| garden-ivy-wall | 藤牆側站 | full | 側靠長春藤磚牆、雙手插口袋，全身入鏡 |
| garden-lawn-leap | 草地騰空 | full | 男子草坪跨步跳起大笑，全身雙腳在內 |
| garden-phone-macro | 近拍花朵 | half | 花園男子彎腰用手機拍花，半身 |
| garden-picnic-recline | 野餐側躺 | full | 男子側躺野餐布拿葡萄看鏡頭 |
| garden-sunflower-tall | 向日葵比高 | full | 全身站向日葵旁仰望一手扶莖一手扠腰 |
| garden-walk-toward | 迎面走來 | full | 男子走在花叢小徑整理袖口，看側邊，全身入鏡 |
| indoor-armchair | 單人椅翹腳 | half | 男子坐皮椅一手托腮一手放扶手，翹腳看鏡頭 |
| indoor-banister-lean | 樓梯扶手 | full | 樓梯底倚扶手的女生，全身 |
| indoor-bed-edge | 床邊捧杯 | full | 坐床邊雙手握馬克杯望窗外，全身含赤腳入鏡 |
| indoor-bed-read | 床上閱讀 | full | 女子盤坐床上看書拿馬克杯，全身含雙腳 |
| indoor-blanket-wrap | 毯子裹身 | half | 沙發上女子裹針織毯微笑 |
| indoor-bookcase | 書櫃前翻書 | full | 戴眼鏡男子倚書櫃翻書 |
| indoor-chair-backward | 反坐椅子 | full | 全身反坐木椅下巴靠手臂看鏡頭 |
| indoor-counter-lean | 流理台倚靠 | full | 男子倚流理台雙手撐檯面、腳交叉微笑，全身入鏡 |
| indoor-cufflink | 鏡前扣袖扣 | half | 男子站衣櫃前低頭扣袖扣，半身 |
| indoor-curtain-open | 拉開窗簾 | full | 雙手拉開白窗簾的女生，全身赤腳 |
| indoor-desk-lamp | 書桌寫字 | half | 書桌前一手持筆一手托腮看檯燈，腰部以上入鏡 |
| indoor-desk-stretch | 書桌伸懶腰 | full | 男子坐辦公椅後仰伸懶腰，全身含拖鞋，桌上有筆電檯燈耳機 |
| indoor-dumbbell | 客廳舉啞鈴 | full | 客廳男子單手啞鈴彎舉另手扠腰，全身 |
| indoor-entry-door | 玄關出門 | full | 男子在玄關拿鑰匙拉門把回頭看鏡頭 |
| indoor-floor-bedside | 地板倚床 | full | 全身坐地板背靠床邊捧杯望窗外 |
| indoor-floor-book | 躺地讀書 | full | 男子仰躺地毯舉書閱讀、雙腿屈起，全身入鏡 |
| indoor-flower-vase | 桌前插花 | half | 女子站桌前插花入瓶，半身 |
| indoor-french-press | 濾壓煮咖啡 | half | 廚房壓法式濾壓壺的男生，半身 |
| indoor-game-pad | 沙發前打電動 | full | 盤腿坐地握遊戲手把，全身入鏡 |
| indoor-hallway-walk | 走廊走來 | full | 長洋裝女子從明亮走廊走來拎小提包，全身 |
| indoor-kitchen-whisk | 廚房料理 | full | 廚房女子攪拌麵糊回頭笑，全身 |
| indoor-living-dance | 客廳跳舞 | full | 女子戴耳機客廳跳舞閉眼笑 |
| indoor-mirror-collar | 鏡前整裝 | full | 全身站鏡前整理衣領，鏡中有倒影 |
| indoor-morning-twist | 晨起伸展 | full | 男子床邊雙臂展開閉眼深呼吸，全身入鏡，扭轉不明顯 |
| indoor-pan-flip | 爐前甩鍋 | full | 男子在廚房持鍋鏟與平底鍋微笑，全身入鏡 |
| indoor-plant-mist | 照顧盆栽 | full | 蹲著噴水澆盆栽的女生，全身 |
| indoor-records-box | 翻看唱片 | full | 坐木地板翻黑膠箱、拿唱片看鏡頭，全身入鏡 |
| indoor-repot | 盆栽換盆 | full | 男子蹲在報紙上換盆，雙腳在內抬頭看鏡頭 |
| indoor-shelf-reach | 書架取書 | full | 女子踮腳從書架取書，全身 |
| indoor-sofa-sprawl | 沙發攤坐 | full | 男子攤坐沙發雙腳放腳凳看鏡頭笑 |
| indoor-tea-table | 矮桌倒茶 | half | 半身跪坐矮桌前倒茶 |
| indoor-tie-mirror | 鏡前打領帶 | half | 男子對鏡打領帶看鏡頭，白襯衫，腰帶處入鏡 |
| indoor-vinyl | 放黑膠唱片 | half | 女子雙手放黑膠唱片上唱盤，微笑，半身 |
| indoor-window-mug | 窗邊咖啡 | half | 窗邊拿馬克杯望窗外的男生，半身至大腿 |
| indoor-window-seat | 窗台小坐 | full | 側坐窗台軟墊，書放膝上看窗外，全身入鏡 |
| indoor-yoga-lunge | 瑜伽伸展 | full | 女子瑜伽墊側弓步，一手上伸，全身雙腳入鏡 |
| landmark-arch-exit | 穿過拱門 | full | 拱門下風衣男子整理衣襟，全身 |
| landmark-arch-frame | 門洞框景 | full | 女子站拱門中央雙手扶門框 |
| landmark-backpack-pass | 背包行走 | full | 全身背後背包走過城堡前，側臉看遠方 |
| landmark-bike-wave | 單車經過 | full | 男子騎單車揮手，背景艾菲爾鐵塔，全身入鏡 |
| landmark-bridge-walk | 橋上漫步 | full | 男子長大衣圍巾走在橋上，雙手插口袋，全身入鏡 |
| landmark-camera-strap | 相機掛胸 | half | 胸前掛相機、背後鐵塔的男生，半身 |
| landmark-coffee-sip | 地標喝咖啡 | half | 半身喝外帶咖啡，背景艾菲爾鐵塔，下緣約在腰臀間 |
| landmark-column-lean | 石柱倚靠 | full | 女子倚古蹟石柱抬頭看建築，全身含涼鞋 |
| landmark-guidebook | 讀旅遊書 | half | 男子拿旅遊書推眼鏡望向競技場，半身 |
| landmark-hat-wave | 揮帽合影 | full | 女子舉帽揮舞另手扠腰，背景鐵塔 |
| landmark-leap-split | 地標跨跳 | full | 全身跳躍跨步，艾菲爾鐵塔在後，腳下留白約21% |
| landmark-look-up | 仰望建築 | full | 女子站鐵塔前仰頭驚嘆，雙手背後，全身入鏡 |
| landmark-low-wall | 矮牆小坐 | full | 女子坐石牆上雙腳交叉，側臉微笑，全身入鏡 |
| landmark-map-find | 拿地圖找路 | full | 廣場拿地圖抬頭看鐵塔的女生，全身 |
| landmark-map-open | 攤開地圖 | half | 半身戴棒球帽攤開地圖，轉頭看鐵塔，下緣約在腰部 |
| landmark-night-lights | 夜景剪影 | full | 夜晚男子站鐵塔前插口袋抬頭，全身含靴 |
| landmark-peace-sign | 比耶合照 | half | 紅毛衣女子雙手比V，鐵塔在後，半身 |
| landmark-pigeons | 廣場餵鴿 | full | 戴貝雷帽女子蹲著撒飼料給鴿子 |
| landmark-pillar-stand | 柱前站姿 | full | 全身靠石柱雙手插袋望遠方（背後另有一根石柱貼近頭部但屬場景） |
| landmark-plaza-bench | 廣場長椅 | full | 女子坐廣場長椅捧相機望向地標，全身入鏡 |
| landmark-plaza-cross-legs | 廣場席地坐 | full | 男子盤腿坐廣場，旁有相機，全身入鏡 |
| landmark-point-top | 指向塔頂 | full | 鐵塔下指向塔頂的男生，全身 |
| landmark-postcard | 寫明信片 | half | 露天座寫明信片、筆停嘴邊看鏡頭，背景鐵塔 |
| landmark-river-rail | 河岸扶欄 | full | 碎花洋裝草帽女子倚河岸欄杆回頭笑，全身，遠景有鐵塔 |
| landmark-statue-mimic | 模仿雕像 | full | 男子在雕像旁模仿舉手扠腰 |
| landmark-steps-run | 階梯小跑 | full | 全身提裙上階梯回頭笑 |
| landmark-steps-sit | 廣場階梯坐 | full | 女子坐大階梯雙手撐後、腿交疊看鏡頭，全身入鏡 |
| landmark-steps-think | 階梯沉思 | half | 男子坐階梯雙手托下巴望向遠方，半身 |
| landmark-suitcase-sit | 坐行李箱 | full | 坐行李箱上微笑的男生，全身 |
| landmark-suitcase-walk | 走向地標 | full | 背對相機拉行李箱朝鐵塔走、撩頭髮，全身入鏡 |
| landmark-tickets | 秀出門票 | half | 黃上衣女子舉兩張門票眨眼，腰上半身，背景博物館 |
| landmark-tower-palm | 掌心托塔 | full | 洋裝女子對鐵塔伸掌錯位，全身 |
| landmark-tower-push | 推倒高塔 | full | 男子做推比薩斜塔的錯位動作 |
| landmark-wall-steps | 城牆歇坐 | full | 全身坐城牆石階雙腿交疊雙手撐地 |
| landmark-wish-fountain | 許願池祈願 | half | 女子背對許願池閉眼合十，胸部以上入鏡 |
| other-autumn-bench | 落葉長椅 | full | 女子坐落葉長椅雙手捧熱飲，全身入鏡 |
| other-basketball | 球場運球 | full | 球場運球的男生，全身 |
| other-bike-fix | 蹲修單車 | full | 蹲在腳踏車旁調鏈條、抬頭笑，全身入鏡 |
| other-bubbles | 公園吹泡泡 | half | 黃針織衫女子吹泡泡，腰上半身，公園背景 |
| other-camera-aim | 街拍舉相機 | half | 條紋T男子舉相機對鏡頭，半身 |
| other-ferris-balloon | 摩天輪氣球 | full | 女子拿氣球回頭微笑，背景摩天輪 |
| other-film-camera | 底片相機 | full | 全身老街舉底片相機對鏡頭 |
| other-fishing | 河邊釣魚 | full | 男子坐折疊椅握釣竿看浮標，全身入鏡 |
| other-frisbee | 跳接飛盤 | full | 男子在草地跳起伸手接飛盤，全身入鏡 |
| other-ice-cream | 吃冰淇淋 | half | 半身咬甜筒看鏡頭，背景藍天與木棧道 |
| other-lantern-alley | 燈籠巷回眸 | full | 燈籠老街旗袍女子扶燈籠穗回眸，全身 |
| other-lantern-gaze | 燈籠仰望 | half | 男子半身仰頭看紅燈籠，下緣約在腰胯但被外套遮住 |
| other-leaves-kick | 踢起落葉 | full | 全身落葉步道踢葉子低頭看 |
| other-leaves-toss | 拋撒落葉 | half | 女子楓樹下雙手拋落葉仰頭笑，腰上入鏡 |
| other-motorbike | 機車倚坐 | full | 倚復古機車雙手抱胸的男生，全身 |
| other-night-market | 夜市小吃 | half | 半身咬烤串微笑看鏡頭，背景燈籠攤位 |
| other-night-market-tea | 夜市逛街 | full | 男子夜市拿珍奶插口袋走路，全身 |
| other-platform-suitcase | 月台等車 | full | 月台女子提皮箱側臉望遠，全身 |
| other-puddle-boots | 雨鞋踩水 | full | 女子撐透明傘踩水窪笑 |
| other-rain-hood | 雨中帽兜 | half | 半身雨中拉帽兜抬頭看天 |
| other-rice-field | 稻田小路 | full | 女子走稻田小路手撫稻穗，草帽白洋裝，全身入鏡 |
| other-riverbank-basket | 河堤草坡 | full | 女子坐河堤草坡抱野餐籃撥頭髮望向河面，全身入鏡 |
| other-riverside-icecream | 河堤散步 | full | 河堤赤腳走路拿冰淇淋與鞋的女生，全身 |
| other-skate-push | 滑板滑行 | full | 單腳踩滑板、另一腳後蹬，全身入鏡 |
| other-snow-catch | 雪中接雪 | half | 毛帽羽絨衣女子閉眼接雪，半身 |
| other-snowball | 雪地丟雪球 | full | 男子在雪地做丟雪球動作 |
| other-snowman-scarf | 替雪人圍巾 | full | 全身蹲在雪人旁圍圍巾回頭笑 |
| other-sparkler | 仙女棒畫圈 | half | 女子夜晚手持仙女棒畫圈微笑，腰上入鏡 |
| other-station-sign | 車站站牌 | full | 男子站站牌旁一手搭牌一手拎背包，全身入鏡 |
| other-temple-steps | 廟埕石階 | full | 坐廟前石階雙手交握的男生，全身 |
| other-tree-tunnel | 樹洞背影 | full | 白長裙女子背對走在樹隧道，全身含鞋 |

## 第一輪重產後複審

依指南提示詞重產 11 張後再審一次：11 張，通過 8，不通過 3。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| cafe-balcony-rail | 通過 | 男子站在露台欄杆內側，前臂靠欄杆手持杯子望向街景，全身含雙腳入鏡 |
| cafe-laptop-arms | 通過 | 戴眼鏡男子坐木桌前雙手抱胸看筆電，桌上有咖啡，全身入鏡 |
| cafe-sketchbook | 通過 | 格紋襯衫男子坐窗邊持鉛筆在素描本上，抬眼望窗外，桌上有咖啡，全身入鏡 |
| cafe-window-bar | 通過 | 女子側背坐吧台高腳椅，一手撐下巴一手搭杯，穿米色外套，全身入鏡 |
| cafe-window-silhouette | 不通過 | 下緣剛好切在毛衣下擺／胯部附近；畫面為正常受光而非逆光柔和剪影，與 pose 描述不符 |
| landmark-scarf-side | 通過 | 穿駝色大衣女子雙手攏圍巾側臉望向富士山，半身；湖面地平線落在領口下方，略近但未穿過脖子 |
| other-haystack | 不通過 | 遠方田野地平線／樹線落在下巴到脖子高度，貼著下巴 |
| other-kite | 通過 | 運動外套女子一手高舉拉風箏線仰頭看，另一手握線軸，全身入鏡 |
| other-maple-lean | 通過 | 黑色高領男子倚紅葉楓樹，雙手插袋一腳踩樹幹抬頭看紅葉，全身入鏡 |
| other-snow-footprints | 不通過 | 遠處山丘稜線從臉部／下巴高度穿過頭後方 |
| other-train-window | 通過 | 女子坐火車窗邊座位，雙手放膝上包包望向海景，全身入鏡；頭未明顯靠窗但可接受 |

## 第二輪重產後複審

把相機高度與地平線規則擴到山、地標、其他場景後重產仍不通過的 3 張（主審看圖判定）：3 張，通過 2，不通過 1。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| cafe-window-silhouette | 不通過 | 6：正常受光的側臉，不是背對窗戶的逆光剪影 |
| other-haystack | 通過 | 全身坐姿、腳靠近下緣，田野地平線在胸口高度 |
| other-snow-footprints | 通過 | 全身回眸、腳靠近下緣，雪地地平線在腰部高度 |

## 第三輪重產後複審

再重產 1 張（主審看圖判定）：1 張，通過 0，不通過 1。

| slug | 結果 | 問題／畫面 |
|---|---|---|
| cafe-window-silhouette | 不通過 | 6：三輪都產出順光側臉，Gemini 做不出「背對窗戶逆光剪影」；構圖本身（半身、下緣在大腿、窗框在身側）符合指南，先保留，建議改 catalog 的姿勢描述為「側身站在窗邊，窗外光打在臉側」 |
