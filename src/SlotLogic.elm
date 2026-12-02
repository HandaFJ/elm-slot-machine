module SlotLogic exposing
    ( Model
    , Msg(..)
    , ReelState(..)
    , Symbol(..)
    , evaluateWin
    , getSymbol
    , initialModel
    , isSpinning
    , modelDecoder
    , nextSymbol
    , symbolGenerator
    , update
    )

import Json.Decode as Decode
import Random
import Time


type Symbol
    = Seven
    | Bar
    | Bell
    | Cherry
    | Lemon


type ReelState
    = Stopped Symbol
    | Spinning Symbol


type alias Model =
    { coins : Int
    , bet : Int
    , reels : ( ReelState, ReelState, ReelState )
    , message : String
    }


initialModel : Model
initialModel =
    { coins = 50
    , bet = 1
    , reels = ( Stopped Seven, Stopped Seven, Stopped Seven )
    , message = "BET枚数を選んでSPINを押してください"
    }


modelDecoder : Decode.Decoder Model
modelDecoder =
    Decode.map2
        (\coins bet ->
            { initialModel
                | coins = coins
                , bet = clamp 1 20 bet
            }
        )
        (Decode.field "coins" Decode.int)
        (Decode.field "bet" Decode.int)


type Msg
    = ChangeBet Int
    | Spin
    | TickAnimation Time.Posix
    | ClickStop Int
    | StopReel Int Symbol
    | RecoverCoin Time.Posix


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        ChangeBet newBet ->
            let
                clampedBet =
                    clamp 1 20 newBet
            in
            ( { model | bet = clampedBet }, Cmd.none )

        Spin ->
            if isSpinning model.reels then
                ( model, Cmd.none )

            else if model.coins < model.bet then
                ( { model | message = "コインが足りません！" }, Cmd.none )

            else
                let
                    ( r1, r2, r3 ) =
                        model.reels
                in
                ( { model
                    | coins = model.coins - model.bet
                    , reels =
                        ( Spinning (getSymbol r1)
                        , Spinning (getSymbol r2)
                        , Spinning (getSymbol r3)
                        )
                    , message = "回転中... STOPボタンで止めてください"
                  }
                , Cmd.none
                )

        TickAnimation _ ->
            let
                ( r1, r2, r3 ) =
                    model.reels

                advance state =
                    case state of
                        Spinning sym ->
                            Spinning (nextSymbol sym)

                        Stopped sym ->
                            Stopped sym
            in
            ( { model | reels = ( advance r1, advance r2, advance r3 ) }, Cmd.none )

        ClickStop reelIndex ->
            ( model, Random.generate (StopReel reelIndex) symbolGenerator )

        StopReel reelIndex finalSymbol ->
            let
                ( r1, r2, r3 ) =
                    model.reels

                newReels =
                    case reelIndex of
                        1 ->
                            ( Stopped finalSymbol, r2, r3 )

                        2 ->
                            ( r1, Stopped finalSymbol, r3 )

                        3 ->
                            ( r1, r2, Stopped finalSymbol )

                        _ ->
                            model.reels

                ( payout, resultMsg ) =
                    case newReels of
                        ( Stopped s1, Stopped s2, Stopped s3 ) ->
                            evaluateWin model.bet ( s1, s2, s3 )

                        _ ->
                            ( 0, model.message )
            in
            ( { model
                | reels = newReels
                , coins = model.coins + payout
                , message = resultMsg
              }
            , Cmd.none
            )

        RecoverCoin _ ->
            ( { model
                | coins = model.coins + 1
                , message = "時間経過ボーナス：コインを1枚獲得しました！"
              }
            , Cmd.none
            )


isSpinning : ( ReelState, ReelState, ReelState ) -> Bool
isSpinning ( r1, r2, r3 ) =
    List.any
        (\r ->
            case r of
                Spinning _ ->
                    True

                Stopped _ ->
                    False
        )
        [ r1, r2, r3 ]


getSymbol : ReelState -> Symbol
getSymbol state =
    case state of
        Stopped s ->
            s

        Spinning s ->
            s


nextSymbol : Symbol -> Symbol
nextSymbol sym =
    case sym of
        Seven ->
            Bar

        Bar ->
            Bell

        Bell ->
            Cherry

        Cherry ->
            Lemon

        Lemon ->
            Seven


symbolGenerator : Random.Generator Symbol
symbolGenerator =
    Random.uniform Seven [ Bar, Bell, Cherry, Lemon ]


evaluateWin : Int -> ( Symbol, Symbol, Symbol ) -> ( Int, String )
evaluateWin bet ( s1, s2, s3 ) =
    if s1 == Seven && s2 == Seven && s3 == Seven then
        let
            win =
                bet * 50
        in
        ( win, "BIG BONUS!! 7揃い！ +" ++ String.fromInt win ++ "枚" )

    else if s1 == Bar && s2 == Bar && s3 == Bar then
        let
            win =
                bet * 20
        in
        ( win, "BAR揃い！ +" ++ String.fromInt win ++ "枚" )

    else if s1 == Bell && s2 == Bell && s3 == Bell then
        let
            win =
                bet * 10
        in
        ( win, "ベル揃い！ +" ++ String.fromInt win ++ "枚" )

    else if s1 == Lemon && s2 == Lemon && s3 == Lemon then
        let
            win =
                bet * 5
        in
        ( win, "レモン揃い！ +" ++ String.fromInt win ++ "枚" )

    else if s1 == Cherry || s2 == Cherry || s3 == Cherry then
        let
            cherryCount =
                List.length (List.filter (\s -> s == Cherry) [ s1, s2, s3 ])

            win =
                bet * (cherryCount * 2)
        in
        ( win, "チェリー入賞！ +" ++ String.fromInt win ++ "枚" )

    else
        ( 0, "ハズレ... もう一度挑戦！" )