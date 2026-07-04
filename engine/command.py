import os
import pyttsx3
import speech_recognition as sr
import eel
import time


def speak(text):
    text = str(text)
    engine = pyttsx3.init("sapi5")
    voices = engine.getProperty("voices")
    engine.setProperty("voice", voices[0].id)
    engine.setProperty("rate", 174)
    eel.DisplayMessage(text)
    engine.say(text)
    eel.receiverText(text)
    engine.runAndWait()


def takecommand():

    r = sr.Recognizer()

    with sr.Microphone() as source:
        print("listening....")
        eel.DisplayMessage("listening....")
        r.pause_threshold = 1
        r.adjust_for_ambient_noise(source)

        audio = r.listen(source, 10, 6)

    try:
        print("recognizing")
        eel.DisplayMessage("recognizing....")
        query = r.recognize_google(audio, language="en-in")
        print(f"user said: {query}")
        eel.DisplayMessage(query)
        time.sleep(2)

    except Exception as e:
        return ""

    return query.lower()


@eel.expose
def allCommands(message=1):

    if message == 1:
        query = takecommand()
        print(query)
        eel.senderText(query)
    else:
        query = message
        eel.senderText(query)

    try:

        # ============================
        # New Commands
        # ============================

        if "facebook" in query:
            from engine.features import openFacebook

            openFacebook()

        elif "instagram" in query:
            from engine.features import openInstagram

            openInstagram()

        elif "one note" in query or "onenote" in query:
            from engine.features import openOneNote

            openOneNote()

        elif "microsoft store" in query or "store" in query:
            from engine.features import openMicrosoftStore

            openMicrosoftStore()

        elif (
            "shutdown" in query
            or "shut down" in query
            or "turn off laptop" in query
            or "turn off computer" in query
        ):
            from engine.features import shutdownLaptop

            shutdownLaptop()
        elif (
            "restart" in query
            or "reboot" in query
            or "restart laptop" in query
            or "restart computer" in query
        ):
            from engine.features import restartLaptop

            restartLaptop()

        # ============================
        # Existing Commands
        # ============================

        elif "open" in query:
            from engine.features import openCommand

            openCommand(query)

        elif "on youtube" in query:
            from engine.features import PlayYoutube

            PlayYoutube(query)

        elif "send message" in query or "phone call" in query or "video call" in query:
            from engine.features import findContact, whatsApp, makeCall, sendMessage

            contact_no, name = findContact(query)

            if contact_no != 0:

                speak("Which mode you want to use whatsapp or mobile")
                preferance = takecommand()
                print(preferance)

                if "mobile" in preferance:

                    if "send message" in query or "send sms" in query:
                        speak("what message to send")
                        message = takecommand()
                        sendMessage(message, contact_no, name)

                    elif "phone call" in query:
                        makeCall(name, contact_no)

                    else:
                        speak("please try again")

                elif "whatsapp" in preferance:

                    message = ""

                    if "send message" in query:
                        message = "message"
                        speak("what message to send")
                        query = takecommand()

                    elif "phone call" in query:
                        message = "call"

                    else:
                        message = "video call"

                    whatsApp(contact_no, query, message, name)

        else:
            from engine.features import geminai

            geminai(query)

    except:
        print("error")

    eel.ShowHood()

#============================
# New Commands for playing music
#============================
def playMusic(song_name=None):
    """Play a song from the local Music folder.
    If song_name is not given (or not found), plays a random track.
    """
    import random

    music_dir = os.path.join(os.path.expanduser("~"), "Music")

    try:
        if not os.path.exists(music_dir):
            speak("Music folder not found.")
            return

        songs = [
            f
            for f in os.listdir(music_dir)
            if f.lower().endswith((".mp3", ".wav", ".m4a", ".aac", ".flac", ".wma"))
        ]

        if not songs:
            speak("No music files found.")
            return

        if song_name:
            song_name = (
                song_name.lower()
                .replace("play music", "")
                .replace("play song", "")
                .replace("play", "")
                .strip()
            )

            matches = [s for s in songs if song_name in s.lower()]

            if matches:
                song = matches[0]
            else:
                speak("Song not found. Playing another song.")
                song = random.choice(songs)
        else:
            song = random.choice(songs)

        speak(f"Playing {os.path.splitext(song)[0]}")
        os.startfile(os.path.join(music_dir, song))

    except Exception as e:
        print("Error:", e)
        speak("Unable to play music.")
