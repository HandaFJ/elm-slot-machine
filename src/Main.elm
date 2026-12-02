port module Main exposing (main)

import Browser
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (onClick, onInput)
import Json.Decode as Decode
import Json.Encode as Encode
import SlotLogic exposing (Model, Msg(..), ReelState(..), Symbol(..), evaluateWin, getSymbol, initialModel, isSpinning, modelDecoder)
import Time


port saveState : Encode.Value -> Cmd msg


main : Program Decode.Value Model Msg
main =
    Browser.element
        { init = init
        , view = view
        , update = updateWithSave
        , subscriptions = subscriptions
        }


init : Decode.Value -> ( Model, Cmd Msg )
init flags =
    case Decode.decodeValue modelDecoder flags of
        Ok savedModel ->
            ( savedModel, Cmd.none )

        Err _ ->
            ( initialModel, saveModelCmd initialModel )


encodeModel : Model -> Encode.Value
encodeModel model =
    Encode.object
        [ ( "coins", Encode.int model.coins )
        , ( "bet", Encode.int model.bet )
        ]


saveModelCmd : Model -> Cmd Msg
saveModelCmd model =
    saveState (encodeModel model)


updateWithSave : Msg -> Model -> ( Model, Cmd Msg )
updateWithSave msg model =
    let
        ( nextModel, logicCmd ) =
            SlotLogic.update msg model

        shouldSave =
            case msg of
                ChangeBet _ ->
                    True

                RecoverCoin _ ->
                    True

                StopReel _ _ ->
                    not (isSpinning nextModel.reels)

                Spin ->
                    nextModel.coins /= model.coins

                _ ->
                    False

        saveCmd =
            if shouldSave then
                saveModelCmd nextModel

            else
                Cmd.none
    in
    ( nextModel, Cmd.batch [ logicCmd, saveCmd ] )


subscriptions : Model -> Sub Msg
subscriptions model =
    let
        recoverySub =
            Time.every (5 * 60 * 1000) RecoverCoin

        animationSub =
            if isSpinning model.reels then
                Time.every 80 TickAnimation

            else
                Sub.none
    in
    Sub.batch [ recoverySub, animationSub ]


view : Model -> Html Msg
view model =
    let
        ( r1, r2, r3 ) =
            model.reels

        spinning =
            isSpinning model.reels
    in
    div [ style "font-family" "sans-serif", style "max-width" "800px", style "margin" "20px auto", style "padding" "20px", style "border" "2px solid #333", style "border-radius" "8px" ]
        [ node "style"
            []
            [ text """
                .bottom-panel {
                  display: flex;
                  gap: 24px;
                  margin-top: 24px;
                }
                .paytable-box {
                  flex: 1;
                  order: 1;
                  border: 1px solid #ccc;
                  padding: 16px;
                  border-radius: 8px;
                }
                .bet-box {
                  flex: 1;
                  order: 2;
                  border: 1px solid #ccc;
                  padding: 16px;
                  border-radius: 8px;
                }
                @media (max-width: 640px) {
                  .bottom-panel {
                    flex-direction: column;
                  }
                  .bet-box {
                    order: 1;
                  }
                  .paytable-box {
                    order: 2;
                  }
                }
              """
            ]
        , h1 [ style "text-align" "center", style "margin-top" "0" ] [ text "SLOT MACHINE" ]
        , div [ style "background" "#222", style "color" "#fff", style "padding" "24px", style "border-radius" "8px", style "text-align" "center" ]
            [ div [ style "font-size" "1.2rem", style "margin-bottom" "16px", style "color" "#ffd700" ]
                [ text ("所持コイン: " ++ String.fromInt model.coins ++ " 枚  |  現在のBET: " ++ String.fromInt model.bet ++ " 枚") ]
            , div [ style "display" "flex", style "justify-content" "center", style "gap" "12px", style "margin-bottom" "20px", style "flex-wrap" "wrap" ]
                [ viewReel 1 r1
                , viewReel 2 r2
                , viewReel 3 r3
                ]
            , div [ style "min-height" "1.5em", style "margin-bottom" "16px", style "font-weight" "bold", style "color" "#4ade80" ]
                [ text model.message ]
            , button
                [ onClick Spin
                , disabled (spinning || model.coins < model.bet)
                , style "padding" "12px 48px"
                , style "font-size" "1.2rem"
                , style "font-weight" "bold"
                , style "cursor" (if spinning then "not-allowed" else "pointer")
                , style "background" (if spinning then "#555" else "#e11d48")
                , style "color" "#fff"
                , style "border" "none"
                , style "border-radius" "4px"
                ]
                [ text "SPIN" ]
            ]
        , div [ class "bottom-panel" ]
            [ div [ class "paytable-box" ]
                [ h3 [ style "margin-top" "0" ] [ text "配当表 (BET数 × 倍率)" ]
                , table [ style "width" "100%", style "border-collapse" "collapse" ]
                    [ thead []
                        [ tr [ style "border-bottom" "1px solid #ccc", style "text-align" "left" ]
                            [ th [ style "padding" "6px" ] [ text "役" ]
                            , th [ style "padding" "6px" ] [ text "倍率" ]
                            , th [ style "padding" "6px" ] [ text "現在BET時の配当" ]
                            ]
                        ]
                    , tbody []
                        [ viewPayRow "7️⃣ 7️⃣ 7️⃣" 50 model.bet
                        , viewPayRow "🅱️ 🅱️ 🅱️" 20 model.bet
                        , viewPayRow "🔔 🔔 🔔" 10 model.bet
                        , viewPayRow "🍋 🍋 🍋" 5 model.bet
                        , viewPayRow "🍒 (1個につき)" 2 model.bet
                        ]
                    ]
                
                ]
            , div [ class "bet-box" ]
                [ h3 [ style "margin-top" "0" ] [ text "投入コイン選択 (1〜20)" ]
                , viewBetSlider model.bet spinning
                ]
            ]
        ]


viewBetSlider : Int -> Bool -> Html Msg
viewBetSlider currentBet isDisabled =
    let
        handleInput rawStr =
            case String.toInt rawStr of
                Just val ->
                    ChangeBet val

                Nothing ->
                    ChangeBet currentBet
    in
    div [ style "display" "flex", style "flex-direction" "column", style "gap" "12px" ]
        [ div [ style "display" "flex", style "justify-content" "space-between", style "align-items" "baseline" ]
            [ span [ style "font-size" "0.9rem", style "color" "#555" ] [ text "BET枚数" ]
            , span [ style "font-size" "1.5rem", style "font-weight" "bold", style "color" "#2563eb" ]
                [ text (String.fromInt currentBet ++ " 枚") ]
            ]
        , input
            [ type_ "range"
            , Html.Attributes.min "1"
            , Html.Attributes.max "20"
            , value (String.fromInt currentBet)
            , disabled isDisabled
            , onInput handleInput
            , style "width" "100%"
            , style "cursor" (if isDisabled then "not-allowed" else "pointer")
            ]
            []
            , p [ style "font-size" "0.85rem", style "color" "#666", style "margin-bottom" "0" ]
                    [ text "※ 5分ごとに自動でコインが1枚回復します。" ]
        ]


viewReel : Int -> ReelState -> Html Msg
viewReel index state =
    let
        ( symbol, canStop ) =
            case state of
                Stopped s ->
                    ( s, False )

                Spinning s ->
                    ( s, True )
    in
    div [ style "display" "flex", style "flex-direction" "column", style "align-items" "center", style "gap" "8px" ]
        [ div
            [ style "width" "90px"
            , style "height" "110px"
            , style "background" "#fff"
            , style "color" "#111"
            , style "font-size" "3rem"
            , style "display" "flex"
            , style "align-items" "center"
            , style "justify-content" "center"
            , style "border-radius" "6px"
            , style "box-shadow" "inset 0 0 10px rgba(0,0,0,0.5)"
            ]
            [ text (symbolToEmoji symbol) ]
        , button
            [ onClick (ClickStop index)
            , disabled (not canStop)
            , style "width" "90px"
            , style "padding" "8px"
            , style "font-weight" "bold"
            , style "cursor" (if canStop then "pointer" else "not-allowed")
            ]
            [ text "STOP" ]
        ]


symbolToEmoji : Symbol -> String
symbolToEmoji sym =
    case sym of
        Seven ->
            "7️⃣"

        Bar ->
            "🅱️"

        Bell ->
            "🔔"

        Cherry ->
            "🍒"

        Lemon ->
            "🍋"


viewPayRow : String -> Int -> Int -> Html Msg
viewPayRow label multiplier currentBet =
    tr [ style "border-bottom" "1px solid #eee" ]
        [ td [ style "padding" "6px" ] [ text label ]
        , td [ style "padding" "6px" ] [ text ("× " ++ String.fromInt multiplier) ]
        , td [ style "padding" "6px", style "font-weight" "bold" ] [ text (String.fromInt (multiplier * currentBet) ++ " 枚") ]
        ]