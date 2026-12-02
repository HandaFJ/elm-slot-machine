module SlotLogicTest exposing (suite)

import Expect
import Json.Decode as Decode
import Json.Encode as Encode
import SlotLogic exposing (..)
import Test exposing (Test, describe, test)
import Time


suite : Test
suite =
    describe "SlotLogic 網羅テスト"
        [ betTests
        , spinTests
        , animationAndStopTests
        , payoutTests
        , recoveryAndDecoderTests
        ]


betTests : Test
betTests =
    describe "ChangeBet（投入コイン変更）"
        [ test "1〜20の範囲内の値をそのまま設定できる" <|
            \_ ->
                let
                    ( nextModel, _ ) =
                        update (ChangeBet 12) initialModel
                in
                nextModel.bet
                    |> Expect.equal 12
        , test "下限（1）未満の値は1にクランプされる" <|
            \_ ->
                let
                    ( nextModel, _ ) =
                        update (ChangeBet 0) initialModel
                in
                nextModel.bet
                    |> Expect.equal 1
        , test "上限（20）超の値は20にクランプされる" <|
            \_ ->
                let
                    ( nextModel, _ ) =
                        update (ChangeBet 25) initialModel
                in
                nextModel.bet
                    |> Expect.equal 20
        ]


spinTests : Test
spinTests =
    describe "Spin（リール回転開始）"
        [ test "コインが足りていて停止中ならBET分減算され3リールがSpinningになる" <|
            \_ ->
                let
                    startModel =
                        { initialModel
                            | coins = 50
                            , bet = 5
                            , reels = ( Stopped Seven, Stopped Bar, Stopped Bell )
                        }

                    ( nextModel, _ ) =
                        update Spin startModel
                in
                ( nextModel.coins
                , nextModel.reels
                , isSpinning nextModel.reels
                )
                    |> Expect.equal
                        ( 45
                        , ( Spinning Seven, Spinning Bar, Spinning Bell )
                        , True
                        )
        , test "所持コインとBET枚数が同数（ちょうど足りる）場合はスピンできる" <|
            \_ ->
                let
                    startModel =
                        { initialModel | coins = 10, bet = 10 }

                    ( nextModel, _ ) =
                        update Spin startModel
                in
                ( nextModel.coins, isSpinning nextModel.reels )
                    |> Expect.equal ( 0, True )
        , test "所持コインがBET枚数未満ならコイン減算も回転もせずエラーメッセージを出す" <|
            \_ ->
                let
                    startModel =
                        { initialModel | coins = 3, bet = 5 }

                    ( nextModel, _ ) =
                        update Spin startModel
                in
                ( nextModel.coins
                , isSpinning nextModel.reels
                , nextModel.message
                )
                    |> Expect.equal ( 3, False, "コインが足りません！" )
        , test "すでに回転中の場合は再スピンせずコインも減らさない" <|
            \_ ->
                let
                    spinningModel =
                        { initialModel
                            | coins = 50
                            , bet = 5
                            , reels = ( Spinning Seven, Spinning Bar, Stopped Bell )
                            , message = "回転中... STOPボタンで止めてください"
                        }

                    ( nextModel, _ ) =
                        update Spin spinningModel
                in
                ( nextModel.coins, nextModel.reels, nextModel.message )
                    |> Expect.equal ( 50, spinningModel.reels, spinningModel.message )
        ]


animationAndStopTests : Test
animationAndStopTests =
    describe "TickAnimation と StopReel（アニメーションと停止）"
        [ test "TickAnimationでSpinningのリールだけ次の絵柄へ進み、Stoppedは維持される" <|
            \_ ->
                let
                    model =
                        { initialModel
                            | reels = ( Spinning Seven, Spinning Lemon, Stopped Bell )
                        }

                    ( nextModel, _ ) =
                        update (TickAnimation (Time.millisToPosix 80)) model
                in
                nextModel.reels
                    |> Expect.equal ( Spinning Bar, Spinning Seven, Stopped Bell )
        , test "1つ目のリールを止めても残りが回転中なら配当は加算されずメッセージも維持される" <|
            \_ ->
                let
                    model =
                        { initialModel
                            | coins = 40
                            , bet = 10
                            , reels = ( Spinning Seven, Spinning Seven, Spinning Seven )
                            , message = "回転中... STOPボタンで止めてください"
                        }

                    ( nextModel, _ ) =
                        update (StopReel 1 Seven) model
                in
                ( nextModel.coins, nextModel.reels, nextModel.message )
                    |> Expect.equal
                        ( 40
                        , ( Stopped Seven, Spinning Seven, Spinning Seven )
                        , "回転中... STOPボタンで止めてください"
                        )
        , test "3つすべてのリールが停止すると配当が反映される" <|
            \_ ->
                let
                    model =
                        { initialModel
                            | coins = 40
                            , bet = 2
                            , reels = ( Stopped Bell, Stopped Bell, Spinning Bell )
                        }

                    ( nextModel, _ ) =
                        update (StopReel 3 Bell) model
                in
                ( nextModel.coins, isSpinning nextModel.reels )
                    |> Expect.equal ( 40 + 2 * 10, False )
        ]


payoutTests : Test
payoutTests =
    describe "evaluateWin（役判定と配当倍率）"
        [ test "7揃いはBET×50" <|
            \_ ->
                evaluateWin 3 ( Seven, Seven, Seven )
                    |> Expect.equal ( 150, "BIG BONUS!! 7揃い！ +150枚" )
        , test "BAR揃いはBET×20" <|
            \_ ->
                evaluateWin 4 ( Bar, Bar, Bar )
                    |> Expect.equal ( 80, "BAR揃い！ +80枚" )
        , test "ベル揃いはBET×10" <|
            \_ ->
                evaluateWin 2 ( Bell, Bell, Bell )
                    |> Expect.equal ( 20, "ベル揃い！ +20枚" )
        , test "レモン揃いはBET×5" <|
            \_ ->
                evaluateWin 6 ( Lemon, Lemon, Lemon )
                    |> Expect.equal ( 30, "レモン揃い！ +30枚" )
        , test "チェリー1つはBET×2" <|
            \_ ->
                evaluateWin 5 ( Cherry, Bar, Lemon )
                    |> Expect.equal ( 10, "チェリー入賞！ +10枚" )
        , test "チェリー2つはBET×4" <|
            \_ ->
                evaluateWin 5 ( Cherry, Bell, Cherry )
                    |> Expect.equal ( 20, "チェリー入賞！ +20枚" )
        , test "チェリー3つはBET×6（同絵柄3つよりチェリー判定が優先される現行仕様を確認）" <|
            \_ ->
                evaluateWin 3 ( Cherry, Cherry, Cherry )
                    |> Expect.equal ( 18, "チェリー入賞！ +18枚" )
        , test "いずれの役にも該当しない場合は配当0でハズレメッセージになる" <|
            \_ ->
                evaluateWin 10 ( Seven, Bar, Bell )
                    |> Expect.equal ( 0, "ハズレ... もう一度挑戦！" )
        ]


recoveryAndDecoderTests : Test
recoveryAndDecoderTests =
    describe "RecoverCoin と modelDecoder"
        [ test "RecoverCoinで所持コインが1枚増える" <|
            \_ ->
                let
                    model =
                        { initialModel | coins = 12 }

                    ( nextModel, _ ) =
                        update (RecoverCoin (Time.millisToPosix 300000)) model
                in
                nextModel.coins
                    |> Expect.equal 13
        , test "正常なJSONをデコードするとcoinsとbetが復元されbetは1〜20に収まる" <|
            \_ ->
                let
                    jsonVal =
                        Encode.object
                            [ ( "coins", Encode.int 120 )
                            , ( "bet", Encode.int 15 )
                            ]
                in
                Decode.decodeValue modelDecoder jsonVal
                    |> Result.map (\m -> ( m.coins, m.bet ))
                    |> Expect.equal ( Ok ( 120, 15 ) )
        , test "JSON内のbetが範囲外でもデコード時に1〜20へクランプされる" <|
            \_ ->
                let
                    jsonVal =
                        Encode.object
                            [ ( "coins", Encode.int 30 )
                            , ( "bet", Encode.int 999 )
                            ]
                in
                Decode.decodeValue modelDecoder jsonVal
                    |> Result.map .bet
                    |> Expect.equal ( Ok 20 )
        , test "不正なJSON構造の場合はDecode.Errを返す" <|
            \_ ->
                let
                    invalidVal =
                        Encode.object [ ( "coins", Encode.string "not-a-number" ) ]
                in
                Decode.decodeValue modelDecoder invalidVal
                    |> Result.mapError (\_ -> "err")
                    |> Expect.equal ( Err "err" )
        ]