# Handoff: Bible Verses → ProPresenter 7 slides app

This file hands off a first conversation (2026-12-07) to a new session. It contains:
1. Instructions for the new session.
2. A structured summary of what the user wants.
3. The user's messages, word for word (they were dictated by voice, so they contain transcription quirks and some were cut off mid-sentence).

Nothing has been built yet. The project folder contains the user's screen recording of their current ProPresenter workflow. Not inspected yet.

---

## 1. Instructions for the new session (from the user)

Do these in order:

1. **Analyze everything the user said** (section 3 is the source of truth; section 2 is a summary of it).
2. **Analyze the requirements** the user stated.
3. **Watch the video in this project directory and analyze it.** The user calls this *a very important step*. Read the screen precisely: actions, buttons, menus and labels are written as text on screen. Read them; don't guess. The video shows the user's usage flows (single-language, two-language, groups labeled by reference, changing group colors).
   - You will likely need to extract frames (e.g. with `ffmpeg`). If a tool isn't installed, ask before installing it.
4. **Research.** You may spawn a researcher agent. Topics include:
   - the ProPresenter 7 `.pro` file format (not publicly documented; community reverse-engineered protobuf definitions exist)
   - how themes/templates and text boxes are stored
   - groups and group colors in a presentation
   - how ProPresenter stores its Bible translations, and where verse text could come from
   - import/export options and the ProPresenter network API
   
   If possible, **test locally** (e.g. generate a `.pro` file and check it imports).
   **Before installing any third-party repository from GitHub, tell the user and get approval.**
5. **Write a requirements list.** Include *all* of the user's ideas, including the ones labeled "later": the user will decide what's now, later, or never when reviewing the final concept. Structure everything they said. Fill gaps where needed, clearly marked as your assumptions.
6. **Another agent** should then write a **feasibility and architecture draft**. It should cover:
   - how it can be done and what's needed
   - how complex it would be
   - which direction to take, and what to start with and build next
   - platform: native macOS app vs. multi-platform. It runs on a Mac Mini.
   - UI: in-browser UI vs. a complete desktop app
   - language and stack
7. **Present the final concept** to the user for review. They decide scope (now / later / not).

User working preference: when the user says "what if…", "can we…" or proposes an idea, treat it as a topic to discuss, not an instruction. Act only on an explicit go-ahead.

---

## 2. Structured summary (prepared by the assistant; the verbatim text in section 3 wins over this)

### Context and why
- The user serves on their church's ProPresenter 7 team. Before each service the team gets a list of the Bible verses that will be mentioned, and puts them on screen.
- Pain points with ProPresenter's built-in Bible input:
  - The book name must match **exactly** in the search box, and names differ per translation.
  - Chapter and verse are typed one at a time, by hand.
  - The pick-list menu is very small and closes as soon as the mouse leaves it, so you have to be slow and precise.

### Core pipeline
Paste a list of verse references, pick the translation(s), and get ProPresenter slides out, ready to import into the presentation.

### Parsing references
- v1: exact matching only is acceptable.
- Later: tolerate small typos and different spellings or styles. Idea: parse the list, then ask the user to check and confirm the result.

### Output
- Slides use the user's **existing Bible-verse theme** in ProPresenter:
  - **Single language:** 2 text boxes, verse text and reference.
  - **Two languages:** 4 text boxes, verse and reference for each translation.
- The output is **one complete presentation**:
  - each reference becomes a **group** labeled with the reference (e.g. "John 3:16–18")
  - each group's **color** can be set (in ProPresenter you click the first slide of a group and change its color). This is shown in the video.

### Flows
**Single language** (one chosen translation):
1. One verse per slide.
2. Continuous: the next verse joins the current slide **if it fits completely** in the text box. Otherwise it starts a new slide.
3. Join only one-line verses.
4. Manual configuration (the "heavy" option): per verse, the user chooses whether to break to a new slide, join the previous one, or give it its own slide.

**Two languages** (two translations on one slide):
1. One verse per slide, each language with its own reference.
2. Break to a new slide only when the next verse doesn't fit with the previous one. Fitting must be checked for **both** translations.
3. Join one-line verses.
4. Manual configuration, as in the single-language flow.

All of these splitting behaviors are optional settings.

### Extra ideas (in scope for the concept; the user decides priority later)
- A preview before export.
- Import ProPresenter themes and map their text boxes (verse/reference, per language) to the flows, so the app isn't hard-wired to one theme.

### Platform
- Runs on a **Mac Mini**.
- Open questions: native macOS vs. multi-platform; browser UI vs. full app; language and stack.

### Known technical notes
- ProPresenter 7 `.pro` files are protobuf-based and not officially documented. Generating them is feasible but needs care. The video, plus a real exported presentation and theme from the user's setup, are the key references. Ask the user for sample files if they aren't in the folder.
- Open: where verse text comes from. It could be ProPresenter's installed Bibles, a public-domain or licensed source, or an API. Translation licensing may matter.

---

## 3. The user's messages, verbatim

**Message 1**
> So I want to start a new project. I'm serving in church in pro presenter team, like with the pro presenter 7, and we always, before the ceremony, before the service, we take notes of which Bible verses will be in this ceremony mentioned, so that we could put them on the screen. So what I want to do is create, but it's why I want to do this first of all is because in pro presenter it's inconvenient, because you have to either completely precisely type in the search box the book from the Bible, like the name of it, and in each translation it's different. Like you have to specify the name of the book precisely on the 100% match, and then like you have to manually type the 1 by 1 for each verse, manually type the which chapter it is and which verse. And since it's a simple text box, it's like only the 100% match or it fails, so that makes it inconvenient. And the choosing menu is also inconvenient because it's like very small, and as soon as you move the mouse out of this like text box menu, then it closes it and you have to open it again. So you have to be like very slow and

**Message 2** (sent in several parts; the user interrupted between them)
> and precise with your mouse. So what I want to do is to create an app in which I would be able to paste like a list of the Bible verses, for example, and it's also fine for it to be like in the first version, let it be like only 100% match also. But then let's think how we could also like cover some small typos and like different stylings automatically. So one of the ideas that came to my mind is, for example, to parse it and then ask the person to check. And so something like that. It's just the direction, no need like brainstorm on this. But then I wanted to create pro presenter slides directly, which I would be able to import into my presentation in pro presenter. So I have already in pro presenter a theme for the Bible verse, and there are like either 2 or 4 text boxes, which is basically like a verse and a reference, and then if there are 2 languages on the screen, then for each language. And there is a theme for that, like the theme of the slide for the Bible verses. And and so what I want to do is like the very basic like pipeline

> So like the very basic pipeline would be, I paste a list and I just get straight out of it slides with verses. I have recorded you a video with my usage flows. You can check it, and you can like be precise with reading the screen, because there are a lot of like things are written in text, for example actions and buttons, so you wouldn't need to guess, like read the labels. And the flows there are the following. First, like for one of the services, we do a single language, so it has to use single language theme with only one verse text box and one reference box, and then to fill in the verses of the specific verses of the specific translation, for example, which we have chosen. And then we would be also able, for example, to make it either break on each new verse like a new slide, or for it to be continuous. But then we could also, for example, as a side setting, we could either, when not breaking on new verse, so we are just combined, like the next verse just follows

> Like the next verse just follows on the same slide. So I would add a setting which would either first just add a next verse if it fits completely to the slide, or like to the text box of the slide, or if the whole verse doesn't fit there, then we put this verse already on a new slide. Or for example, allowing combining just one line verses, something like that. Or also a possible one would be to, maybe that would be too heavy, but just as an idea, to allow the user to configure it if he wants. And then one more idea of such a setting would be

**Message 3**
> Okay, I guess I haven't came up with another one, but like as one of the heavy one would be for the user to like configure manually how much slide he wants, like breaking, not breaking, adding a separate single slide just for this verse or not, so something like that. And the next flow would be, for example, when doing double languages. First of all, of course, also a simple one. We just put one verse on a slide of each language, of each translation, and then also a reference, and it's just one slide per verse, and that's all. Second option, like second flow, would be, for example, doing the same, but breaking on a new verse only if it doesn't fit to the previous text field with the previous verse together. Like the same idea as for the single language flow, but here we would have to consider both translations. Or then also, like all the same as a single language, the ability to, for example, join one-liners, one-line verses, or like configuring everything manually, something like that. But it should be all like optional, you know. Yeah, and then I think we could, for example, add a

**Message 4**
> either like a preview add or add a, I don't know, some allowing importing themes and then constructing like joining a theme to text boxes to the program, you know, to the flows, something like that could also be an idea. And then one more flow that I forgot to mention is that I want it all as a complete presentation then. And in the presentation, there would be, like there are groups, but I don't like they're already not grouped by, but labeled with the reference. And I want to, if you would tap like to the first slide of the verse sequence, like of one reference, then you would be able to change the color. So I want to change the group color of each like verse series. It's also in the video.

**Message 5** (sent in two parts)
> Like everything that I mentioned to do later, let's also consider it now, but like I would review the final concept also and decide what we do now, what we don't do now, what we do later. But I will just give you some more context. Also, yeah, just some more context. We do a application for Mac Mini. It is possible, like I'm not sure, first of all, if we do like a native Mac application or some kind of like multi-platform, then I also don't know if we like want to use a in-browser like UI, or we want to create like a complete app. And I also want you to do the following. Like, these are already instructions for you. I want you to gather my whole conversation and the instructions into like one prompt, and I want you first to analyze everything I have said. Then I would want you to analyze the requirements I have stated. I would want you to watch the video I have in this directory and analyze it. This is a very important step. And then I want you to do the following: research, or you can spend a researcher on if it is possible, and if it's like maybe even

> Maybe even test it locally if it is possible, but before installing any third-party repositories from GitHub, let me know. Then I would also want you to complete like all requirements into like all my ideas into requirement list, something like that, and structure like everything I have said and all the ideas. And fill in some things if needed, and then you analyze how we can do it, like just an easy like, you know, draft, which think how we can do it, what do we need for it, how complex it would be, in which way we should go, like start from what and go with what, also those questions, like platform, multi-platform, single platform, for Mac Mini, and how we do it, what language do we use, and so on. Another like agent should do that. Now I want you to gather all of these including like bare text conversation I have like from previous prompts, and everything I have stated in this prompt, like gather it all together as a single file for a new session. It is a handoff.
