"""Generate data/messages_labeled.jsonl (120 messages, 60/60 dev/test).

Messages are constructed deterministically from explicit spec tables, so
gold labels are exact by construction. Resolved dates are computed with the
engine's own resolver (dates.py) — the parse metric then measures extraction,
not date arithmetic.
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine" / "src"))

from shiftplanner.llm.dates import resolve_expressions  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402

WEEK = datetime(2026, 7, 13)  # Monday of the sample week
OUT = Path(__file__).resolve().parents[1] / "data" / "messages_labeled.jsonl"

DAY_WORDS = ["pazartesi", "salı", "çarşamba", "perşembe", "cuma", "cumartesi", "pazar"]


def at(day: int, hour: int, minute: int = 0) -> str:
    return (WEEK + timedelta(days=day, hours=hour, minutes=minute)).isoformat()


def gold(intent, employee, counterpart, exprs, sent_at, shift=None, reason=None,
         clarify=False, question=None, urgency=None):
    resolved = resolve_expressions(exprs, datetime.fromisoformat(sent_at))
    urg = urgency
    if urg is None and resolved and resolved[0]:
        delta = (datetime.fromisoformat(resolved[0]).date()
                 - datetime.fromisoformat(sent_at).date()).days
        urg = "same_day" if delta == 0 else "next_day" if delta == 1 else "future"
    return {
        "intent": intent, "employee": employee, "counterpart": counterpart,
        "date_expressions": exprs, "resolved_dates": resolved, "shift": shift,
        "reason": reason, "urgency": urg or "future",
        "needs_clarification": clarify,
        "clarification_question": question,
    }


def build_specs():
    """(kind, message, sender, sent_at, gold) tuples."""
    s = []

    # ---------------- natural: sickness absence (18)
    sick_msgs = [
        ("abi yarın gelemiyorum hastayım ateşim var", "Ece", at(4, 22, 10), "yarın", "sick"),
        ("kardiye cumartesi gelmicem başım çok ağrıyor", "Mert", at(3, 21, 5), "cumartesi", "sick"),
        ("yarın çıkamadım yatakdan kustum sabaha kadar", "Buse", at(1, 23, 40), "yarın", "sick"),
        ("bugün rapor aldım hastaneyim", "Gökhan", at(2, 8, 15), "bugün", "sick"),
        ("salı gelemicem doktora gidiyorum", "İrem", at(0, 20, 30), "salı", "sick"),
        ("perşembe yokum ateşim 39 dereca", "Kaan", at(2, 19, 50), "perşembe", "sick"),
        ("yarın sabah hastanedeyim annem ameliyat olcak gelmicem", "Sinem", at(5, 21, 0), "yarın", "family"),
        ("pazar günü yokum zatre oldum", "Tolga", at(5, 12, 0), "pazar", "sick"),
        ("abi yarın akşam gelmiyicim boğazım şişmiş", "Oğuz", at(3, 20, 15), "yarın", "sick"),
        ("çarşamba raporum var gidemedim", "Can", at(1, 22, 0), "çarşamba", "sick"),
        ("yarın hastayım midem bulanıyor", "Zeynep", at(2, 21, 30), "yarın", "sick"),
        ("cuma sabahı doktordan çıkamadım gelmicem", "İsmail", at(3, 21, 45), "cuma", "sick"),
        ("yarin aksam gelmicem ateşim var", "Ece", at(4, 22, 30), "yarin", "sick"),
        ("cumartesi yokum hastayım", "Ali", at(4, 18, 0), "cumartesi", "sick"),
        ("salı akşamına kadar raporluyum", "Burak", at(0, 19, 20), "salı", "sick"),
        ("öbür gün gelemem griptayim", "Merve", at(4, 22, 45), "öbür gün", "sick"),
        ("yarın sabah tamirhanedeyim gelmicem", "Yusuf", at(1, 20, 10), "yarın", "personal"),
        ("bugün biraz halsizim ama gelirim", "Deniz", at(2, 9, 0), "bugün", None),
    ]
    for msg, sender, sent, expr, reason in sick_msgs:
        intent = "other" if "gelirim" in msg else "absence"
        s.append(("natural", msg, sender, sent,
                  gold(intent, sender, None, [expr] if reason else [], sent,
                       reason=reason if reason else None,
                       clarify=(intent != "other" and not expr and reason))))

    # ---------------- natural: personal absence / leave_request (24)
    personal = [
        ("yarın gelemiyorum annem hastanede", "Ece", at(4, 22, 10), "yarın", "absence", "family"),
        ("haftaya salı izin alabilir miyim düğün var", "Zeynep", at(1, 15, 0), "haftaya salı", "leave_request", "family"),
        ("cuma izinli olabilirmiyim ailecek tatile gidiyoruz", "Mert", at(2, 14, 30), "cuma", "leave_request", "family"),
        ("ayın 20'si izin verirsen çok iyi olur köye gidiyorum", "Hüseyin", at(2, 16, 0), "ayın 20'si", "leave_request", "personal"),
        ("yarın şehir dışındayım gelmez", "Buse", at(3, 21, 0), "yarın", "absence", "personal"),
        ("pazartesi izinliyim eşimin işi çıktı", "Selin", at(5, 20, 0), "pazartesi", "absence", "family"),
        ("haftaya perşembe izin alabilirmiyim sınavım var", "Oğuz", at(0, 13, 0), "haftaya perşembe", "leave_request", "personal"),
        ("yarın evde su basın var gelmiyicem", "Kaan", at(4, 22, 20), "yarın", "absence", "personal"),
        ("cumartesi akşamını Ece'yle değişsek olur mu, o pazar benim yerime gelsin", "Mert", at(2, 15, 0), None, "swap", None),
        ("salı Akşamını Can'la değiştursek ben çarşamba girerim", "Ali", at(0, 16, 40), None, "swap", None),
        ("kardiye çarşamba Buse yapsın ben perşembe varım", "İrem", at(1, 18, 0), None, "swap", None),
        ("cuma gecesi Tolga benim yerime baksın ben cumartesi girerim", "Sinem", at(2, 20, 30), None, "swap", None),
    ]
    # explicit day pairs for swaps (day words appear inside the message)
    swap_days = [("cumartesi", "pazar"), ("salı", "çarşamba"), ("çarşamba", "perşembe"),
                 ("cuma", "cumartesi")]
    pi = 0
    for msg, sender, sent, expr, intent, reason in personal:
        if intent == "swap":
            d1, d2 = swap_days[pi % 4]
            pi += 1
            parts = msg.split()
            counterpart = next((w.strip(",!'?") for w in parts
                                if w.strip(",!'?").rstrip("'’")
                                in ("Ece", "Can", "Buse", "Tolga")), None)
            s.append(("natural", msg, sender, sent,
                      gold("swap", sender, counterpart, [d1, d2], sent)))
        else:
            s.append(("natural", msg, sender, sent,
                      gold(intent, sender, None, [expr], sent, reason=reason)))

    leave_more = [
        ("haftaya çarşamba izin olursa düğüne gidecem", "Burak", at(1, 12, 0), "haftaya çarşamba"),
        ("ayın 24'ü izinli sayılır mıyım tatile çıkıyorum", "Gökhan", at(3, 17, 20), "ayın 24'ü"),
        ("perşembe izin istiyorum evde işler var", "Merve", at(1, 11, 30), "perşembe"),
        ("haftaya cuma izin alabilirmiyim ablama gidiyorum", "İsmail", at(2, 10, 0), "haftaya cuma"),
        ("pazar günü izinliyim akrabalar geliyor", "Ayşe", at(4, 19, 0), "pazar"),
        ("yarın gelemem işlerim var", "Tolga", at(4, 21, 50), "yarın"),
        ("salı gelemicem okulda işim var", "Kaan", at(0, 21, 15), "salı"),
        ("öbür gün köye gidicem gelmicem", "Yusuf", at(4, 22, 0), "öbür gün"),
        ("cuma izin ver abi maç var", "Mehmet", at(3, 18, 30), "cuma"),
        ("haftaya salı annemi kontrole götürucem", "Selin", at(4, 20, 10), "haftaya salı"),
        ("cumartesi düğün var izinliyim", "Ece", at(3, 14, 0), "cumartesi"),
        ("perşembe gelmiycem kişisel işim var", "Can", at(2, 16, 50), "perşembe"),
    ]
    for msg, sender, sent, expr in leave_more:
        intent = "izinliyim" in msg and "leave_request" or (
            "izin" in msg and "izin ver" not in msg and "iznim" not in msg and "absence")
        # 'izinliyim/izin al/izin ver/izin istiyorum/izin olursa' -> leave_request;
        # 'gelemem/gelmicem' -> absence
        if any(k in msg for k in ("izin al", "izin ver", "izin istiyorum", "izin olursa", "izinli sayılır")):
            intent = "leave_request"
        elif "izinliyim" in msg:
            intent = "absence"
        elif any(k in msg for k in ("gelemem", "gelmicem", "gelmiycem", "gidicem")):
            intent = "absence"
        else:
            intent = "leave_request"
        reason = "family" if any(k in msg for k in ("annem", "ablama", "akraba", "düğün")) else \
                 "personal" if any(k in msg for k in ("işler", "kişisel", "okulda", "köy", "maç", "tatil", "kontrol")) else None
        s.append(("natural", msg, sender, sent, gold(intent, sender, None, [expr], sent, reason=reason)))

    # ---------------- natural: overtime / late / availability (20)
    ot_late = [
        ("yarın akşam ben kalabilirim ekstra", "Can", at(3, 20, 0), "yarın", "overtime_offer", "EVENING"),
        ("cumarteye kalırım extra girerim", "Ali", at(4, 21, 10), "cumarteye", "overtime_offer", None),
        ("pazar sabahı da yaz beni fazla mesai olur", "Mert", at(5, 16, 0), "pazar", "overtime_offer", "MORNING"),
        ("yarın sabah kalabilirim", "Buse", at(4, 22, 0), "yarın", "overtime_offer", "MORNING"),
        ("cuma akşamı ekstra girebilirim", "Oğuz", at(3, 19, 30), "cuma", "overtime_offer", "EVENING"),
        ("salı akşam kalırım", "Ece", at(0, 21, 40), "salı", "overtime_offer", "EVENING"),
        ("yarın akşam ben kalabilirim ekstra", "Tolga", at(2, 20, 50), "yarın", "overtime_offer", "EVENING"),
        ("perşembe fazla mesai yaz abi", "İrem", at(2, 17, 0), "perşembe", "overtime_offer", None),
        ("bugün biraz geç kalcam", "Kaan", at(2, 8, 40), "bugün", "late", None),
        ("bugün geç kalıyorum otobüs gecikti", "Sinem", at(1, 8, 20), "bugün", "late", None),
        ("yarın sabah biraz geç gelicem", "Hüseyin", at(3, 22, 15), "yarın", "late", None),
        ("bugün biraz sonra inicem yaklaşık yarım saat", "Deniz", at(4, 9, 10), "bugün", "late", None),
        ("bugün geç kalcam çocuğu okula bırakıcam", "Ayşe", at(5, 8, 0), "bugün", "late", None),
        ("yarın sabah gecikcem", "Mehmet", at(4, 23, 0), "yarın", "late", None),
        ("cumartesi müsaitim istersen girerim", "Can", at(4, 18, 20), "cumartesi", "availability", None),
        ("pazar boştayım ben varım", "Ece", at(5, 13, 0), "pazar", "availability", None),
        ("haftaya salı müsaitim", "Tolga", at(0, 12, 30), "haftaya salı", "availability", None),
        ("yarın akşam müsaitim girebilirim", "Buse", at(4, 21, 30), "yarın", "availability", "EVENING"),
        ("teşekkürler abi iyi haftalar", "Ali", at(5, 18, 0), None, "other", None),
        ("abi maaş ne zaman yatacak", "Yusuf", at(2, 12, 0), None, "other", None),
    ]
    for msg, sender, sent, expr, intent, shift in ot_late:
        s.append(("natural", msg, sender, sent,
                  gold(intent, sender, None, [expr] if expr else [], sent, shift=shift)))

    # ---------------- hard (40)
    hard = [
        # no date -> clarification (10)
        ("abi gelemiyorum olmadi", "Ece", at(2, 21, 0), gold("absence", "Ece", None, [], at(2, 21, 0), clarify=True, question="Hangi gün için?")),
        ("yarın gelmez gibi duruyor", "Mert", at(3, 22, 0), gold("absence", "Mert", None, [], at(3, 22, 0), clarify=True, question="Hangi gün için?")),
        ("izin alabilir miyim abi", "Buse", at(1, 14, 0), gold("leave_request", "Buse", None, [], at(1, 14, 0), clarify=True, question="Hangi gün için?")),
        ("değişsek olur mu kardiye", "İrem", at(0, 15, 0), gold("swap", "İrem", None, [], at(0, 15, 0), clarify=True, question="Hangi gün ve kim ile değişmek istiyorsun?")),
        ("kalabilirim akşam", "Can", at(4, 20, 0), gold("overtime_offer", "Can", None, [], at(4, 20, 0), clarify=True, question="Hangi gün için?")),
        ("yokum ben o gün", "Tolga", at(2, 19, 0), gold("absence", "Tolga", None, [], at(2, 19, 0), clarify=True, question="Hangi gün için?")),
        ("gelemem işlerim var bi ara konuşuruz", "Sinem", at(5, 16, 0), gold("absence", "Sinem", None, [], at(5, 16, 0), clarify=True, question="Hangi gün için?")),
        ("izin lazım bana bu hafta", "Kaan", at(0, 11, 0), gold("leave_request", "Kaan", None, [], at(0, 11, 0), clarify=True, question="Hangi gün için?")),
        ("akşamı biriyle değiştirmek istiyorum", "Oğuz", at(3, 17, 30), gold("swap", "Oğuz", None, [], at(3, 17, 30), clarify=True, question="Hangi gün ve kim ile değişmek istiyorsun?")),
        ("o gün hasta numarası yapcam şaka şaka gelmicem", "Ece", at(4, 22, 30), gold("absence", "Ece", None, [], at(4, 22, 30), clarify=True, question="Hangi gün için?")),
        # about another person (6)
        ("ali yine gelmedi napıcaz", "Emre", at(2, 14, 0), gold("absence", "Ali", None, ["bugün"], at(2, 14, 0), clarify=True, question="Ali bugün hangi vardiyada yok, haber verdi mi?")),
        ("ece hiç gelmedi akşama kadar bekledik", "Merve", at(5, 21, 0), gold("absence", "Ece", None, ["bugün"], at(5, 21, 0), clarify=True, question="Ece bugün hangi vardiyada yok, haber verdi mi?")),
        ("mehmet usta sabah yokmuş", "Burak", at(0, 12, 0), gold("absence", "Mehmet", None, ["bugün"], at(0, 12, 0), clarify=True, question="Mehmet bugün hangi vardiyada yok, haber verdi mi?")),
        ("deniz bugün gelmedi barı kim açacak", "Hakan", at(4, 13, 0), gold("absence", "Deniz", None, ["bugün"], at(4, 13, 0), clarify=True, question="Deniz bugün hangi vardiyada yok, haber verdi mi?")),
        ("zeynep raporumuş bugün", "Elif", at(2, 10, 0), gold("absence", "Zeynep", None, ["bugün"], at(2, 10, 0), clarify=True, question="Zeynep bugün hangi vardiyada yok, haber verdi mi?")),
        ("tolga yine aklmış işi gücü bırakıp gitmiş", "İsmail", at(5, 17, 0), gold("absence", "Tolga", None, ["bugün"], at(5, 17, 0), clarify=True, question="Tolga bugün hangi vardiyada yok, haber verdi mi?")),
        # nickname / sender-implied / typo (6)
        ("abi ben yarın yokum", "Ece", at(4, 22, 0), gold("absence", "Ece", None, ["yarın"], at(4, 22, 0), reason=None)),
        ("kardi yarın gelmicem", "Tolga", at(3, 21, 20), gold("absence", "Tolga", None, ["yarın"], at(3, 21, 20))),
        ("yrn yokum ben", "Kaan", at(4, 23, 10), gold("absence", "Kaan", None, ["yrn"], at(4, 23, 10))),
        ("çrşmba izinliyim", "İrem", at(0, 20, 0), gold("absence", "İrem", None, ["çrşmba"], at(0, 20, 0), clarify=True, question="Talebi netleştirebilir misiniz?")),
        ("cmt aksam kalabilirim", "Buse", at(4, 21, 0), gold("overtime_offer", "Buse", None, ["cmt"], at(4, 21, 0), shift="EVENING")),
        ("pazartes izin alcam", "Sinem", at(5, 19, 0), gold("leave_request", "Sinem", None, ["pazartes"], at(5, 19, 0))),
        # two intents / ambiguous reading (4)
        ("yarın gelemiyorum ama cumartesi kalabilirim", "Can", at(3, 22, 0), gold("absence", "Can", None, ["yarın", "cumartesi"], at(3, 22, 0), clarify=True, question="Cumartesi kalma teklifi onay mı?")),
        ("iznimi yarına alabilir miyim yoksa haftaya mı", "Oğuz", at(2, 15, 0), gold("leave_request", "Oğuz", None, ["yarın", "haftaya"], at(2, 15, 0), clarify=True, question="Hangi gün için?")),
        ("salı değişsek ya da çarşamba ben girerim", "Mert", at(0, 16, 0), gold("swap", "Mert", None, ["salı", "çarşamba"], at(0, 16, 0), clarify=True, question="Hangi gün ve kim ile değişmek istiyorsun?")),
        ("gelmez gibi duruyorum yarın belki akşam girerim", "Ece", at(4, 21, 40), gold("absence", "Ece", None, ["yarın"], at(4, 21, 40), clarify=True, question="Yarın akşam girecek misin?")),
        # name not in list (4)
        ("Serkan abi yarın gelemiyor dedi", "Emre", at(4, 20, 0), gold("absence", None, None, ["yarın"], at(4, 20, 0), clarify=True, question="Kim için olduğunu netleştirebilir misiniz?")),
        ("Serkan gelmedi bugün", "Merve", at(2, 13, 0), gold("absence", None, None, ["bugün"], at(2, 13, 0), clarify=True, question="Kim için olduğunu netleştirebilir misiniz?")),
        ("yeğenim gelecek yarın ben olmam", "Yusuf", at(4, 22, 20), gold("absence", "Yusuf", None, ["yarın"], at(4, 22, 20), reason="family")),
        ("Serkan'la değiştik biz haberimiz var", "Tolga", at(1, 18, 0), gold("swap", "Tolga", None, [], at(1, 18, 0), clarify=True, question="Kim ile değiştiğinizi ve günü netleştirir misiniz?")),
        # far/fuzzy dates (4)
        ("bayramda izinli olur muyum", "Gökhan", at(2, 12, 0), gold("leave_request", "Gökhan", None, [], at(2, 12, 0), clarify=True, question="Hangi gün için?")),
        ("yazın sonunda izin istiyorum", "Ayşe", at(0, 14, 0), gold("leave_request", "Ayşe", None, [], at(0, 14, 0), clarify=True, question="Hangi gün için?")),
        ("haftaya bi gün izin verecen mi", "Buse", at(3, 16, 0), gold("leave_request", "Buse", None, ["haftaya bi gün"], at(3, 16, 0), clarify=True, question="Hangi gün için?")),
        ("önümüzdeki hafta bir gün gelemem", "Can", at(5, 15, 0), gold("absence", "Can", None, [], at(5, 15, 0), clarify=True, question="Hangi gün için?")),
        # more undated/underspecified (6)
        ("akşam yokum", "Merve", at(3, 16, 20), gold("absence", "Merve", None, [], at(3, 16, 20), clarify=True, question="Hangi gün için?")),
        ("bir gün izin verirsen sewinirim", "Hüseyin", at(2, 13, 15), gold("leave_request", "Hüseyin", None, [], at(2, 13, 15), clarify=True, question="Hangi gün için?")),
        ("bi değişiklik olabilir bu hafta haber veririm", "Tolga", at(0, 19, 45), gold("other", "Tolga", None, [], at(0, 19, 45), clarify=True, question="Ne zaman ve ne için?")),
        ("akşamıcında gelirim ama geç", "Oğuz", at(5, 12, 30), gold("late", "Oğuz", None, [], at(5, 12, 30), clarify=True, question="Hangi gün ve kaç saat geç?")),
        ("Ece'yle aramızda hallettik değişmeyi", "Mert", at(1, 21, 0), gold("swap", "Mert", "Ece", [], at(1, 21, 0), clarify=True, question="Hangi günler için?")),
        ("o çocuk gelmedi bilmem adı", "Emre", at(4, 14, 0), gold("absence", None, None, ["bugün"], at(4, 14, 0), clarify=True, question="Kim için olduğunu netleştirebilir misiniz?")),
    ]
    s.extend(("hard",) + tuple(x) for x in hard)

    # top up natural to exactly 80 with Ek-A-style examples
    extra = [
        ("yarın akşam ben kalabilirim ekstra", "Can", at(2, 20, 0), gold("overtime_offer", "Can", None, ["yarın"], at(2, 20, 0), shift="EVENING")),
        ("bugün biraz geç kalcam", "Kaan", at(1, 8, 30), gold("late", "Kaan", None, ["bugün"], at(1, 8, 30))),
        ("cumartesi akşamını Ece'yle değişsek olur mu", "Mert", at(2, 15, 0), gold("swap", "Mert", "Ece", ["cumartesi", "pazar"], at(2, 15, 0))),
        ("haftaya salı izin alabilir miyim düğün var", "Zeynep", at(4, 15, 10), gold("leave_request", "Zeynep", None, ["haftaya salı"], at(4, 15, 10), reason="family")),
        ("abi yarın gelemiyorum annem hastanede", "Ece", at(5, 22, 10), gold("absence", "Ece", None, ["yarın"], at(5, 22, 10), reason="family")),
        ("cuma akşamı Mert'le değişsek ben cumartesi girerim", "Ali", at(2, 16, 0), gold("swap", "Ali", "Mert", ["cuma", "cumartesi"], at(2, 16, 0))),
        ("perşembe sabahı müsaitim girebilirim", "Oğuz", at(2, 18, 0), gold("availability", "Oğuz", None, ["perşembe"], at(2, 18, 0), shift="MORNING")),
        ("yarın gelemiyorum arı soktu elim şişti", "Tolga", at(4, 21, 15), gold("absence", "Tolga", None, ["yarın"], at(4, 21, 15), reason="sick")),
        ("pazar gece vardiyasına yaz beni", "Kaan", at(5, 14, 0), gold("overtime_offer", "Kaan", None, ["pazar"], at(5, 14, 0), shift="NIGHT")),
        ("salı hava güzel deniz çağırıyor izin verirsen", "İrem", at(0, 13, 40), gold("leave_request", "İrem", None, ["salı"], at(0, 13, 40), reason="personal")),
        ("bugün geç inicem krası kim açıyor", "Elif", at(4, 8, 50), gold("late", "Elif", None, ["bugün"], at(4, 8, 50))),
        ("çarşamba Çan'la mı değiştik biz", "Buse", at(1, 19, 0), gold("swap", "Buse", None, ["çarşamba"], at(1, 19, 0), clarify=True, question="Kim ile değiştiğinizi netleştirir misiniz?")),
        ("cuma akşam kalırım ekstra", "Sinem", at(3, 20, 40), gold("overtime_offer", "Sinem", None, ["cuma"], at(3, 20, 40), shift="EVENING")),
        ("yarın akşam yokum toplantı var", "Merve", at(3, 17, 10), gold("absence", "Merve", None, ["yarın"], at(3, 17, 10), shift="EVENING", reason="personal")),
        ("haftaya cuma kalabilirim akşam", "Can", at(4, 19, 20), gold("overtime_offer", "Can", None, ["haftaya cuma"], at(4, 19, 20), shift="EVENING")),
        ("bugün biraz gecikcem", "Yusuf", at(5, 8, 25), gold("late", "Yusuf", None, ["bugün"], at(5, 8, 25))),
        ("öbür gün müsaitim yaz beni", "Ece", at(4, 18, 40), gold("availability", "Ece", None, ["öbür gün"], at(4, 18, 40))),
        ("yarın gelemicem dişçiye gidiyorum", "Zeynep", at(2, 20, 55), gold("absence", "Zeynep", None, ["yarın"], at(2, 20, 55), reason="personal")),
    ]
    s.extend(("natural",) + tuple(x) for x in extra)
    return s


def main() -> int:
    scenario = load_scenario()
    specs = build_specs()
    natural = [x for x in specs if x[0] == "natural"]
    hard = [x for x in specs if x[0] == "hard"]
    assert len(natural) >= 80, f"natural {len(natural)}"
    assert len(hard) == 40, f"hard {len(hard)}"
    natural = natural[:80]

    def split(items, n_dev):
        return items[:n_dev], items[n_dev:]

    dev_n, test_n = split(natural, 40)
    dev_h, test_h = split(hard, 20)
    ordered = dev_n + dev_h + test_n + test_h

    records = []
    for i, (kind, msg, sender, sent, g) in enumerate(ordered, start=1):
        split_name = "dev" if i <= 60 else "test"
        rec = {
            "id": f"m{i:03d}", "split": split_name, "kind": kind,
            "message": msg, "sender": sender, "sent_at": sent, "gold": g,
        }
        records.append(rec)

    # sanity: gold employees exist (or None)
    for r in records:
        emp = r["gold"]["employee"]
        if emp is not None and scenario.employee_by_name(emp) is None:
            raise SystemExit(f"{r['id']}: unknown gold employee {emp}")
        cp = r["gold"]["counterpart"]
        if cp is not None and scenario.employee_by_name(cp) is None:
            raise SystemExit(f"{r['id']}: unknown gold counterpart {cp}")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", encoding="utf-8") as f:
        for r in records:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
    print(f"wrote {len(records)} records -> {OUT}")
    print(f"dev={sum(1 for r in records if r['split']=='dev')} "
          f"test={sum(1 for r in records if r['split']=='test')} "
          f"natural={sum(1 for r in records if r['kind']=='natural')} "
          f"hard={sum(1 for r in records if r['kind']=='hard')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
