import Foundation

/// What the rule-based planner produced for each `PlanFixtures.scenarios()` entry, recorded from the planner as it
/// was before it moved behind `PlanEngine` (Phase 0). A change here is a change in planning behaviour: update it only
/// on purpose, by printing `PlanFixtures.fingerprint` for the scenario.
///
/// Changed on purpose (18 Dec 2026): parent help now stays within the support hours, so in the Grade 10 week (one
/// hour of help) the fifth subject of each day, Social Science, gets no help.
enum PlannerGolden {
    static let fingerprints: [String: String] = [
        "levelC.firstWeek": """
        start=2026-12-14 days=Mon,Tue,Thu,Fri hours=4
        Mon | Computer Skills | 45 | 15 | Computer and office application review | nios:obe-c:104:exemplar-2020:chapter-1:topic-31d0ffc825 | open | auto
        Mon | English | 45 | 15 | Read: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-1 | open | auto
        Mon | Mathematics | 45 | 15 | Factors and multiples | nios:obe-c:103:exemplar-2020:chapter-1:topic-6d45523029 | open | auto
        Mon | Science | 45 | 15 | Scientific thinking | nios:obe-c:105:exemplar-2020:chapter-1:topic-f0ebe34c47 | open | auto
        Mon | Social Science | 60 | 15 | Ancient Human | nios:obe-c:102:exemplar-2020:chapter-1:topic-ff627f6ff7 | open | auto
        Tue | Computer Skills | 45 | 15 | Internet, email and security review | nios:obe-c:104:exemplar-2020:chapter-1:topic-cc418c7683 | open | auto
        Tue | English | 45 | 15 | Speak: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-2 | open | auto
        Tue | Mathematics | 45 | 15 | Prime factorisation | nios:obe-c:103:exemplar-2020:chapter-1:topic-beaac1d55e | open | auto
        Tue | Science | 45 | 15 | Indian contributions to science | nios:obe-c:105:exemplar-2020:chapter-1:topic-368182f715 | open | auto
        Tue | Social Science | 60 | 15 | Social, Economical, Political and Religious Faiths and Beliefs | nios:obe-c:102:exemplar-2020:chapter-1:topic-bd980b1a80 | open | auto
        Thu | Computer Skills | 45 | 15 | Tabs and indentation | nios:obe-c:104:exemplar-2020:chapter-2:topic-27aac30e32 | open | auto
        Thu | English | 45 | 15 | Write: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-3 | open | auto
        Thu | Mathematics | 45 | 15 | HCF, LCM and divisibility | nios:obe-c:103:exemplar-2020:chapter-1:topic-bada89c842 | open | auto
        Thu | Science | 45 | 15 | Science and technology | nios:obe-c:105:exemplar-2020:chapter-1:topic-5084e35196 | open | auto
        Thu | Social Science | 60 | 15 | Indus Valley Civilization | nios:obe-c:102:exemplar-2020:chapter-1:topic-b3630c840d | open | auto
        Fri | Computer Skills | 45 | 15 | Page setup and printing | nios:obe-c:104:exemplar-2020:chapter-2:topic-86e109f25f | open | auto
        Fri | English | 45 | 15 | Read: Amit’s Family | nios:obe-c:109:my-book-of-english:chapter-2:skill-1 | open | auto
        Fri | Mathematics | 45 | 15 | Numbers on the number line | nios:obe-c:103:exemplar-2020:chapter-2:topic-9b4c4e071c | open | auto
        Fri | Science | 45 | 15 | Living and non-living things | nios:obe-c:105:exemplar-2020:chapter-2:topic-e086ae04c9 | open | auto
        Fri | Social Science | 60 | 15 | Evolution of Urban Life | nios:obe-c:102:exemplar-2020:chapter-1:topic-f47b85e7c8 | open | auto
        """,
        "grade10.firstWeek.mathsStarted": """
        start=2026-12-14 days=Mon,Tue,Wed,Thu,Fri,Sat hours=3
        Mon | English | 35 | 15 | Snake Bite | nios:secondary:202:a8c57ff2:chapter-1:lesson | open | auto
        Mon | Mathematics | 35 | 15 | Rational numbers on the number line | nios:secondary:211:c2ffd6be:chapter-1:section-1.5 | open | auto
        Mon | Painting | 35 | 15 | History and appreciation of Indian art from 3000 B.C - 600 A.D | nios:secondary:225:551fb39e:chapter-1:lesson | open | auto
        Mon | Science & Technology | 35 | 15 | How did our ancestors make | nios:secondary:212:66e177c9:chapter-1:section-1.2 | open | auto
        Mon | Social Science | 40 | 0 | Social science as an academic discipline | nios:secondary:213:25822856:chapter-0:section-0.1 | open | auto
        Tue | English | 35 | 15 | How the Squirrel Got Its Stripes | nios:secondary:202:a8c57ff2:chapter-2:lesson | open | auto
        Tue | Mathematics | 35 | 15 | Comparison of rational numbers | nios:secondary:211:c2ffd6be:chapter-1:section-1.6 | open | auto
        Tue | Painting | 35 | 15 | History and appreciation of art from 7th Century A.D - 12 Century A.D | nios:secondary:225:551fb39e:chapter-2:lesson | open | auto
        Tue | Science & Technology | 35 | 15 | The modern measurement systems | nios:secondary:212:66e177c9:chapter-1:section-1.3 | open | auto
        Tue | Social Science | 40 | 0 | Study of social science | nios:secondary:213:25822856:chapter-0:section-0.2 | open | auto
        Wed | English | 35 | 15 | Kondiba-A Hero | nios:secondary:202:a8c57ff2:chapter-3:lesson | open | auto
        Wed | Mathematics | 35 | 15 | Four fundamental operations on rational numbers | nios:secondary:211:c2ffd6be:chapter-1:section-1.7 | open | auto
        Wed | Painting | 35 | 15 | History and appreciation of art from 13 Century A.D - 18 Century A.D | nios:secondary:225:551fb39e:chapter-3:lesson | open | auto
        Wed | Science & Technology | 35 | 15 | Si units | nios:secondary:212:66e177c9:chapter-1:section-1.4 | open | auto
        Wed | Social Science | 40 | 0 | Evolution of human beings | nios:secondary:213:25822856:chapter-0:section-0.3 | open | auto
        Thu | English | 35 | 15 | Tall Trees | nios:secondary:202:a8c57ff2:chapter-4:lesson | open | auto
        Thu | Mathematics | 35 | 15 | Decimal representation of a rational number | nios:secondary:211:c2ffd6be:chapter-1:section-1.8 | open | auto
        Thu | Painting | 35 | 15 | Introduction to Indian Folk Art | nios:secondary:225:551fb39e:chapter-4:lesson | open | auto
        Thu | Science & Technology | 35 | 15 | Particulate nature of matter | nios:secondary:212:66e177c9:chapter-2:section-2.2 | open | auto
        Thu | Social Science | 40 | 0 | Different stages of human development | nios:secondary:213:25822856:chapter-0:section-0.4 | open | auto
        Fri | English | 35 | 15 | A Tiger Comes to Town-I | nios:secondary:202:a8c57ff2:chapter-5:lesson | open | auto
        Fri | Mathematics | 35 | 15 | Rational numbers between two rational numbers | nios:secondary:211:c2ffd6be:chapter-1:section-1.9 | open | auto
        Fri | Painting | 35 | 15 | Renaissance Lesson - 6 Impressionism and Post Impressionism | nios:secondary:225:551fb39e:chapter-5:lesson | open | auto
        Fri | Science & Technology | 35 | 15 | States of matter | nios:secondary:212:66e177c9:chapter-2:section-2.3 | open | auto
        Fri | Social Science | 40 | 0 | Social science and problems of present day society | nios:secondary:213:25822856:chapter-0:section-0.5 | open | auto
        Sat | English | 35 | 15 | A Tiger Comes to Town-II | nios:secondary:202:a8c57ff2:chapter-6:lesson | open | auto
        Sat | Mathematics | 35 | 15 | Irrational numbers | nios:secondary:211:c2ffd6be:chapter-1:section-1.10 | open | auto
        Sat | Painting | 35 | 15 | Impressionism | nios:secondary:225:551fb39e:chapter-6:lesson | open | auto
        Sat | Science & Technology | 35 | 15 | Effect of temperature and pressure on states of matter | nios:secondary:212:66e177c9:chapter-2:section-2.4 | open | auto
        Sat | Social Science | 40 | 0 | The bronze age | nios:secondary:213:25822856:chapter-1:section-1.1 | open | auto
        """,
        "levelC.sourceOnly.firstWeek": """
        start=2026-12-14 days=Mon,Wed,Fri hours=2
        Mon | Mathematics | 20 | 15 | Factors and multiples | nios:obe-c:103:exemplar-2020:chapter-1:topic-6d45523029 | open | auto
        Mon | Science | 20 | 15 | Scientific thinking | nios:obe-c:105:exemplar-2020:chapter-1:topic-f0ebe34c47 | open | auto
        Mon | Social Science | 20 | 15 | Ancient Human | nios:obe-c:102:exemplar-2020:chapter-1:topic-ff627f6ff7 | open | auto
        Mon | Urdu | 20 | 15 | Explore urdu | - | open | auto
        Mon | Yoga & Health | 40 | 15 | Practise yoga & health | - | open | auto
        Wed | Mathematics | 20 | 15 | Prime factorisation | nios:obe-c:103:exemplar-2020:chapter-1:topic-beaac1d55e | open | auto
        Wed | Science | 20 | 15 | Indian contributions to science | nios:obe-c:105:exemplar-2020:chapter-1:topic-368182f715 | open | auto
        Wed | Social Science | 20 | 15 | Social, Economical, Political and Religious Faiths and Beliefs | nios:obe-c:102:exemplar-2020:chapter-1:topic-bd980b1a80 | open | auto
        Wed | Urdu | 20 | 15 | Practise urdu | - | open | auto
        Wed | Yoga & Health | 40 | 15 | Review yoga & health notes | - | open | auto
        Fri | Mathematics | 20 | 15 | HCF, LCM and divisibility | nios:obe-c:103:exemplar-2020:chapter-1:topic-bada89c842 | open | auto
        Fri | Science | 20 | 15 | Science and technology | nios:obe-c:105:exemplar-2020:chapter-1:topic-5084e35196 | open | auto
        Fri | Social Science | 20 | 15 | Indus Valley Civilization | nios:obe-c:102:exemplar-2020:chapter-1:topic-b3630c840d | open | auto
        Fri | Urdu | 20 | 15 | Review urdu notes | - | open | auto
        Fri | Yoga & Health | 40 | 15 | Explore yoga & health | - | open | auto
        """,
        "levelC.reconciled.afterProfileEdit": """
        start=2026-12-14 days=Mon,Tue,Wed,Thu,Fri hours=3
        Mon | Computer Skills | 45 | 15 | Computer and office application review | nios:obe-c:104:exemplar-2020:chapter-1:topic-31d0ffc825 | done | kept
        Mon | English | 30 | 15 | Read: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-1 | open | auto
        Mon | Mathematics | 30 | 15 | Factors and multiples | nios:obe-c:103:exemplar-2020:chapter-1:topic-6d45523029 | open | auto
        Mon | Science | 30 | 15 | Scientific thinking | nios:obe-c:105:exemplar-2020:chapter-1:topic-f0ebe34c47 | open | auto
        Mon | Social Science | 45 | 15 | Ancient Human | nios:obe-c:102:exemplar-2020:chapter-1:topic-ff627f6ff7 | open | auto
        Tue | Computer Skills | 45 | 15 | Internet, email and security review | nios:obe-c:104:exemplar-2020:chapter-1:topic-cc418c7683 | open | kept
        Wed | English | 45 | 15 | Speak: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-2 | open | auto
        Wed | Mathematics | 45 | 15 | Prime factorisation | nios:obe-c:103:exemplar-2020:chapter-1:topic-beaac1d55e | open | auto
        Wed | Science | 45 | 15 | Indian contributions to science | nios:obe-c:105:exemplar-2020:chapter-1:topic-368182f715 | open | auto
        Wed | Social Science | 45 | 15 | Social, Economical, Political and Religious Faiths and Beliefs | nios:obe-c:102:exemplar-2020:chapter-1:topic-bd980b1a80 | open | auto
        Thu | English | 30 | 0 | Library visit | - | open | kept
        Thu | Mathematics | 50 | 15 | HCF, LCM and divisibility | nios:obe-c:103:exemplar-2020:chapter-1:topic-bada89c842 | open | auto
        Thu | Science | 50 | 15 | Science and technology | nios:obe-c:105:exemplar-2020:chapter-1:topic-5084e35196 | open | auto
        Thu | Social Science | 50 | 15 | Indus Valley Civilization | nios:obe-c:102:exemplar-2020:chapter-1:topic-b3630c840d | open | auto
        Fri | English | 45 | 15 | Read: Amit’s Family | nios:obe-c:109:my-book-of-english:chapter-2:skill-1 | open | auto
        Fri | Mathematics | 45 | 15 | Numbers on the number line | nios:obe-c:103:exemplar-2020:chapter-2:topic-9b4c4e071c | open | auto
        Fri | Science | 45 | 15 | Living and non-living things | nios:obe-c:105:exemplar-2020:chapter-2:topic-e086ae04c9 | open | auto
        Fri | Social Science | 45 | 15 | Evolution of Urban Life | nios:obe-c:102:exemplar-2020:chapter-1:topic-f47b85e7c8 | open | auto
        """,
        "levelC.homeWeek.nextWeek": """
        start=2026-12-21 days=Mon,Tue,Thu,Fri hours=4
        Mon | Computer Skills | 45 | 15 | Internet, email and security review | nios:obe-c:104:exemplar-2020:chapter-1:topic-cc418c7683 | open | auto
        Mon | English | 45 | 15 | Read: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-1 | open | auto
        Mon | Mathematics | 45 | 15 | Factors and multiples | nios:obe-c:103:exemplar-2020:chapter-1:topic-6d45523029 | open | auto
        Mon | Science | 45 | 15 | Scientific thinking | nios:obe-c:105:exemplar-2020:chapter-1:topic-f0ebe34c47 | open | auto
        Mon | Social Science | 60 | 15 | Ancient Human | nios:obe-c:102:exemplar-2020:chapter-1:topic-ff627f6ff7 | open | auto
        Tue | Computer Skills | 45 | 15 | Tabs and indentation | nios:obe-c:104:exemplar-2020:chapter-2:topic-27aac30e32 | open | auto
        Tue | English | 45 | 15 | Speak: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-2 | open | auto
        Tue | Mathematics | 45 | 15 | Prime factorisation | nios:obe-c:103:exemplar-2020:chapter-1:topic-beaac1d55e | open | auto
        Tue | Science | 45 | 15 | Indian contributions to science | nios:obe-c:105:exemplar-2020:chapter-1:topic-368182f715 | open | auto
        Tue | Social Science | 60 | 15 | Social, Economical, Political and Religious Faiths and Beliefs | nios:obe-c:102:exemplar-2020:chapter-1:topic-bd980b1a80 | open | auto
        Thu | Computer Skills | 45 | 15 | Page setup and printing | nios:obe-c:104:exemplar-2020:chapter-2:topic-86e109f25f | open | auto
        Thu | English | 45 | 15 | Write: Beena and Amit | nios:obe-c:109:my-book-of-english:chapter-1:skill-3 | open | auto
        Thu | Mathematics | 45 | 15 | HCF, LCM and divisibility | nios:obe-c:103:exemplar-2020:chapter-1:topic-bada89c842 | open | auto
        Thu | Science | 45 | 15 | Science and technology | nios:obe-c:105:exemplar-2020:chapter-1:topic-5084e35196 | open | auto
        Thu | Social Science | 60 | 15 | Indus Valley Civilization | nios:obe-c:102:exemplar-2020:chapter-1:topic-b3630c840d | open | auto
        Fri | Computer Skills | 45 | 15 | Word art | nios:obe-c:104:exemplar-2020:chapter-2:topic-b31782d8dd | open | auto
        Fri | English | 45 | 15 | Read: Amit’s Family | nios:obe-c:109:my-book-of-english:chapter-2:skill-1 | open | auto
        Fri | Mathematics | 45 | 15 | Numbers on the number line | nios:obe-c:103:exemplar-2020:chapter-2:topic-9b4c4e071c | open | auto
        Fri | Science | 45 | 15 | Living and non-living things | nios:obe-c:105:exemplar-2020:chapter-2:topic-e086ae04c9 | open | auto
        Fri | Social Science | 60 | 15 | Evolution of Urban Life | nios:obe-c:102:exemplar-2020:chapter-1:topic-f47b85e7c8 | open | auto
        """
    ]
}
