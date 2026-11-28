/// Made-up people, schools and students for `--dart-define=BACKEND=local`.
///
/// Nothing here is a real credential. `main.dart` reads this only inside its
/// debug-only branch, so the compiler drops it from release builds; the
/// README shows how to check that.
const devSeedJson = r'''
{
  "_note": "DEVELOPMENT ONLY. Made-up accounts and passwords for testing the app before the real backend exists. Loaded only in debug builds by LocalAuthRepository. Never put real people or real passwords in this file.",
  "schools": [
    {
      "id": "sch_kodiaga",
      "name": "Kodiaga",
      "county": "Kisumu"
    },
    {
      "id": "sch_okore",
      "name": "Okore",
      "county": "Kisumu"
    },
    {
      "id": "sch_ogango",
      "name": "Ogango",
      "county": "Kisumu"
    }
  ],
  "educators": [
    {
      "id": "edu_teacher",
      "username": "dev.teacher",
      "firstName": "Tessa",
      "lastName": "Teacher",
      "role": "teacher",
      "schoolIds": [
        "sch_kodiaga"
      ],
      "active": true,
      "mustChangePassword": false,
      "password": "stone-stone-37"
    },
    {
      "id": "edu_lead",
      "username": "dev.lead",
      "firstName": "Leo",
      "lastName": "Lead",
      "role": "leadTeacher",
      "schoolIds": [
        "sch_kodiaga"
      ],
      "active": true,
      "mustChangePassword": false,
      "password": "boat-lamp-57"
    },
    {
      "id": "edu_mentor",
      "username": "dev.mentor",
      "firstName": "Mina",
      "lastName": "Mentor",
      "role": "mentor",
      "schoolIds": [
        "sch_kodiaga",
        "sch_okore"
      ],
      "active": true,
      "mustChangePassword": false,
      "password": "path-lamp-22"
    },
    {
      "id": "edu_coord",
      "username": "dev.coordinator",
      "firstName": "Cora",
      "lastName": "Coordinator",
      "role": "programCoordinator",
      "schoolIds": [],
      "active": true,
      "mustChangePassword": false,
      "password": "reed-boat-18"
    }
  ],
  "students": [
    {
      "id": "stu_01",
      "schoolId": "sch_kodiaga",
      "firstName": "Jane",
      "lastName": "Doe"
    },
    {
      "id": "stu_02",
      "schoolId": "sch_kodiaga",
      "firstName": "John",
      "lastName": "Smith"
    },
    {
      "id": "stu_03",
      "schoolId": "sch_kodiaga",
      "firstName": "Alfred",
      "lastName": "Al"
    },
    {
      "id": "stu_04",
      "schoolId": "sch_kodiaga",
      "firstName": "Boris",
      "lastName": "Cane"
    },
    {
      "id": "stu_05",
      "schoolId": "sch_kodiaga",
      "firstName": "Cathy",
      "lastName": "Le"
    },
    {
      "id": "stu_06",
      "schoolId": "sch_kodiaga",
      "firstName": "Sarah",
      "lastName": "Long"
    },
    {
      "id": "stu_07",
      "schoolId": "sch_kodiaga",
      "firstName": "Tim",
      "lastName": "Bone"
    },
    {
      "id": "stu_08",
      "schoolId": "sch_kodiaga",
      "firstName": "Samantha",
      "lastName": "Bow"
    },
    {
      "id": "stu_09",
      "schoolId": "sch_kodiaga",
      "firstName": "David",
      "lastName": "Mann"
    },
    {
      "id": "stu_10",
      "schoolId": "sch_kodiaga",
      "firstName": "Christopher",
      "lastName": "Robin"
    },
    {
      "id": "stu_11",
      "schoolId": "sch_kodiaga",
      "firstName": "Alicia",
      "lastName": "Tee"
    },
    {
      "id": "stu_12",
      "schoolId": "sch_kodiaga",
      "firstName": "Ophelia",
      "lastName": "Zhou"
    },
    {
      "id": "stu_13",
      "schoolId": "sch_kodiaga",
      "firstName": "Mavis",
      "lastName": "Crowder"
    },
    {
      "id": "stu_14",
      "schoolId": "sch_kodiaga",
      "firstName": "Jason",
      "lastName": "Acara"
    },
    {
      "id": "stu_15",
      "schoolId": "sch_kodiaga",
      "firstName": "Jason",
      "lastName": "Masaram"
    },
    {
      "id": "stu_16",
      "schoolId": "sch_kodiaga",
      "firstName": "Alexander",
      "lastName": "King"
    }
  ]
}
''';
