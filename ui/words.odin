package ui

import "../benches"
import "../restroom"
import "../vending"

Language :: enum {
	Japanese,
	English,
}

Words :: [Language]string

// What becomes of the webcam.
Camera :: enum {
	Permission,
	Loading,
	Search,
	Tracking,
	Centered,
	Denied,
	Camera,
	Unavailable,
	Failed,
}

// What becomes of a file that is dropped: an avatar, or a shape to put into the station.
Avatar :: enum {
	Loading,
	Failed,
	Wrong_File,
	Loading_Shape,
	Shape_Failed,
	Shape_Too_Large,
}

// Where the page has text that depends on more than the language, or that is not in an
// element of its own. The rest is in index.html in both languages.
Place :: enum {
	Title,
	Canvas,
	Year,
	Era,
	Destination,
	Mobile_Destination,
	Reflections,
	Planar,
	Automatic_Ratio,
	Crouch,
	Mute,
	Restart,
	Stats,
	Camera,
	Avatar,
	Offer,
	Drink,
	Keep,
}

@(private, rodata)
labels := #partial [Place]Words{
	.Reflections     = {.Japanese = "水面反射", .English = "Water reflections"},
	.Planar          = {.Japanese = "平面反射", .English = "Planar"},
	.Automatic_Ratio = {.Japanese = "自動", .English = "Auto"},
	.Crouch          = {.Japanese = "かがむ", .English = "Crouch"},
	.Mute            = {.Japanese = "消音", .English = "Mute"},
	.Restart         = {.Japanese = "最初から", .English = "Restart"},
	.Stats           = {.Japanese = "負荷表示", .English = "Stats"},
}

@(private, rodata)
canvas := Words{
	.Japanese = "高円寺駅のホーム。クリックして開始。マウスで視点を回転。TPS と配信ではホイールでズーム。WASD で移動、Shift で走る、C でかがむ、V で FPS、TPS、配信の順に視点を切り替え、N で顔の正面を設定、T で時代を切り替え、R で最初から、M で消音、P で負荷表示、E で自動販売機の飲み物を買い、券売機でカードにチャージ、ベンチに座る（クリックでも可）、Q で飲み、G で飲み物をその場に置く・拾う、H で操作表示、Esc でマウスを解放。VRM ファイルをドロップしてアバターを変更。PLY ファイルをドロップして立体を目の前に置く。2126年は F で水面反射を切り替え。",
	.English  = "Kōenji Station platform. Click to start. Look around with the mouse. Zoom with the wheel in third-person and stream modes. Use WASD to move, Shift to run, C to crouch, V to cycle through first-person, third-person and stream modes, N to recenter your face, T to switch years, R to restart, M to mute, P to toggle stats, E to buy a drink from a vending machine or top up your card at a ticket machine, sit down on a bench and get up again, or use the taps and toilets below, a click to buy or sit as well, Q to drink, G to leave a drink where you look or take it back, H to show controls, and Esc to release the mouse. Drop a VRM file to change avatars, or a PLY file to place its splats or mesh in front of you. In 2126, press F to switch water reflections.",
}

@(private, rodata)
touch_canvas := Words{
	.Japanese = "高円寺駅のホーム。左のスティックで移動、画面をドラッグして見回します。自動販売機の前で飲み物を買えます。カードは改札横の券売機でチャージできます。ベンチには座れ、階段下のお手洗いでは蛇口や水洗を使えます。飲み物をホームに置いておくと、100年後にも残っています。",
	.English  = "Kōenji Station platform. Move with the left stick and drag to look around. You can buy drinks at the vending machines, and top up your card at the ticket machines, sit down on the benches, and use the taps and toilets at the foot of the stairs. A drink that you leave on the platform is still there 100 years later.",
}

@(private, rodata)
present_title := Words{.Japanese = "高円寺　17時24分 ｜ Kōenji, Tokyo", .English = "Kōenji Station at 17:24 | Tokyo"}
@(private, rodata)
future_title := Words{.Japanese = "高円寺　2126年の夏 ｜ Kōenji, Tokyo", .English = "Kōenji Station in Summer 2126 | Tokyo"}

@(private, rodata)
present := Words{.Japanese = "現代", .English = "Present day"}
@(private, rodata)
future := Words{.Japanese = "100年後", .English = "100 years later"}
@(private, rodata)
station := Words{.Japanese = "高円寺", .English = "Kōenji"}

@(private, rodata)
forward := Words{.Japanese = "100年後へ", .English = "Travel to 2126"}
@(private, rodata)
back := Words{.Japanese = "現代に戻る", .English = "Back to 2026"}

@(private, rodata)
camera := [Camera]Words{
	.Permission  = {.Japanese = "カメラの許可を待っています", .English = "Waiting for camera permission"},
	.Loading     = {.Japanese = "トラッキングを準備中…", .English = "Loading tracking…"},
	.Search      = {.Japanese = "顔をカメラに向けてください", .English = "Look at the camera"},
	.Tracking    = {.Japanese = "トラッキング中", .English = "Tracking"},
	.Centered    = {.Japanese = "正面を設定しました", .English = "Centered"},
	.Denied      = {.Japanese = "ブラウザでカメラを許可してください", .English = "Allow camera access in the browser"},
	.Camera      = {.Japanese = "カメラを接続し、他のアプリの使用状況を確認してください", .English = "Check the camera connection and close other camera apps"},
	.Unavailable = {.Japanese = "カメラには HTTPS または localhost が必要です", .English = "Camera requires HTTPS or localhost"},
	.Failed      = {.Japanese = "トラッキングを開始できませんでした", .English = "Could not start tracking"},
}

@(private, rodata)
avatar := [Avatar]Words{
	.Loading         = {.Japanese = "VRM を読み込み中…", .English = "Loading VRM…"},
	.Failed          = {.Japanese = "読み込めませんでした。別の VRM をドロップしてください。", .English = "Could not load avatar. Drop another VRM file."},
	.Wrong_File      = {.Japanese = ".vrm か .ply のファイルをドロップしてください。", .English = "Drop a .vrm or .ply file."},
	.Loading_Shape   = {.Japanese = "PLY を読み込み中…", .English = "Loading PLY…"},
	.Shape_Failed    = {.Japanese = "読み込めませんでした。別の PLY をドロップしてください。", .English = "Could not load it. Drop another PLY file."},
	.Shape_Too_Large = {.Japanese = "PLY が大きすぎます。", .English = "This PLY file is too large."},
}

@(private, rodata)
drinks := [vending.Drink]Words{
	.Water        = {.Japanese = "天然水", .English = "spring water"},
	.Green_Tea    = {.Japanese = "緑茶", .English = "green tea"},
	.Strong_Tea   = {.Japanese = "濃い茶", .English = "strong green tea"},
	.Soda         = {.Japanese = "ソーダ", .English = "soda"},
	.Black_Coffee = {.Japanese = "ブラックコーヒー", .English = "black coffee"},
	.Latte        = {.Japanese = "カフェラテ", .English = "latte"},
	.Apple        = {.Japanese = "林檎ジュース", .English = "apple juice"},
	.Lemon        = {.Japanese = "レモンスカッシュ", .English = "lemon squash"},
	.Coffee       = {.Japanese = "微糖コーヒー", .English = "sweetened coffee"},
	.Cola         = {.Japanese = "コーラ", .English = "cola"},
	.Sport        = {.Japanese = "スポーツドリンク", .English = "sports drink"},
	.Black_Tea    = {.Japanese = "紅茶", .English = "black tea"},
}

// With the drink, its price and what is left on the card.
@(private, rodata)
buying := Words{.Japanese = "%sを買う　¥%d　（残高 ¥%d）", .English = "Buy %s · ¥%d (card ¥%d)"}
@(private, rodata)
too_dear := Words{
	.Japanese = "%s ¥%d　残高不足 ¥%d　改札横の券売機でチャージ",
	.English  = "Not enough for %s · ¥%d (card ¥%d). Top up by the ticket gates",
}
@(private, rodata)
bag_full := Words{.Japanese = "かばんがいっぱいです", .English = "Your bag is full"}
// With the sum and what is left on the card.
@(private, rodata)
topping_up := Words{.Japanese = "¥%d チャージ　（残高 ¥%d）", .English = "Top up ¥%d (card ¥%d)"}
@(private, rodata)
seating := [benches.Offer]Words{
	.None = {},
	.Sit  = {.Japanese = "座る", .English = "Sit down"},
	.Rise = {.Japanese = "立ち上がる", .English = "Stand up"},
}
@(private, rodata)
washing := [restroom.Offer]Words{
	.None      = {},
	.Open_Tap  = {.Japanese = "水を出す", .English = "Turn on the tap"},
	.Close_Tap = {.Japanese = "水を止める", .English = "Turn off the tap"},
	.Flush     = {.Japanese = "流す", .English = "Flush"},
	.Go        = {.Japanese = "用を足す", .English = "Use the urinal"},
	.Finish    = {.Japanese = "済ませる", .English = "Finish"},
}
@(private, rodata)
drinking := Words{.Japanese = "%sを飲む", .English = "Drink the %s"}
// With the drink.
@(private, rodata)
keeping := [type_of(vending.Keep{}.kind)]Words{
	.None     = {},
	.Leave    = {.Japanese = "%sをここに置く", .English = "Leave the %s here"},
	.Take     = {.Japanese = "%sを拾う", .English = "Take back the %s"},
	.Found    = {.Japanese = "100年前に置いた%s", .English = "The %s you left 100 years ago"},
	.No_Room  = {.Japanese = "%sを置く余裕はもうありません", .English = "No room to leave the %s too"},
	.Bag_Full = {.Japanese = "%sを入れるには、かばんがいっぱいです", .English = "Your bag is too full for the %s"},
}
