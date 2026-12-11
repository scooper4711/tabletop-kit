import Foundation
import Testing
@testable import DocumentCapture

struct UprightPictureTests {
    @Test func aPictureTurnedByItsCameraHasUprightPixels() throws {
        let photo = try TestPictures.picture(width: 1100, height: 850, orientation: 6)
        let upright = try #require(UprightPicture.jpeg(from: photo))
        #expect(try TestPictures.pixelSize(of: upright) == CGSize(width: 850, height: 1100))
        #expect(try TestPictures.orientation(of: upright) == 1)
    }

    @Test func aLargePictureIsCappedAtThreeHundredDotsPerInch() throws {
        let photo = try TestPictures.picture(width: 4000, height: 6000)
        let upright = try #require(UprightPicture.jpeg(from: photo))
        #expect(try TestPictures.pixelSize(of: upright) == CGSize(width: 2200, height: 3300))
    }

    @Test func aSmallPictureKeepsEveryPixel() throws {
        let photo = try TestPictures.picture(width: 850, height: 1100, type: .png)
        let upright = try #require(UprightPicture.jpeg(from: photo))
        #expect(try TestPictures.pixelSize(of: upright) == CGSize(width: 850, height: 1100))
    }

    @Test func somethingThatIsntAPictureGivesNothing() {
        #expect(UprightPicture.jpeg(from: Data()) == nil)
        #expect(UprightPicture.jpeg(from: Data("not a picture".utf8)) == nil)
    }
}
