// SKYFORGE — Apache-2.0
// The FAA publications the lessons cite. Every lesson was written for this app from these, and its questions are our own,
// not FAA ones. Page numbers are for FAA-H-8083-25C. Rules were read in December 2026.
import Foundation

extension GroundReference {
    static func handbook(_ chapters: String) -> GroundReference {
        GroundReference(title: "Pilot's Handbook of Aeronautical Knowledge, FAA-H-8083-25C, \(chapters)",
                        url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation/phak")
    }
    static func flying(_ chapters: String) -> GroundReference {
        GroundReference(title: "Airplane Flying Handbook, FAA-H-8083-3C, \(chapters)",
                        url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation/airplane_handbook")
    }
    static func standards(_ tasks: String) -> GroundReference {
        GroundReference(title: "Private Pilot for Airplane Category test standards, FAA-S-ACS-6C, \(tasks)",
                        url: "https://www.faa.gov/training_testing/testing/acs/private_airplane_acs_6.pdf")
    }
    static let pilotRules = GroundReference(title: "14 CFR part 61, rules for pilots", url: "https://www.ecfr.gov/current/title-14/chapter-I/subchapter-D/part-61")
    static let flightRules = GroundReference(title: "14 CFR part 91, rules for flying", url: "https://www.ecfr.gov/current/title-14/chapter-I/subchapter-F/part-91")
    static let informationManual = GroundReference(title: "Aeronautical Information Manual", url: "https://www.faa.gov/air_traffic/publications/atpubs/aim_html/")
}
