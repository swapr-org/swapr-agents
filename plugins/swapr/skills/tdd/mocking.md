# When to Mock

Mock only at **system boundaries**, where the code talks to something it doesn't own:

- Repositories, since unit tests never use a database
- Clients for other swapr services
- S3
- The `Clock`

Don't mock the service's own classes: another service in the same repo, helpers, mappers, validators. Build them for real behind the seam.

For a test at the `ProfileService` seam, `CityService` is one of the service's own classes and runs for real, while both repositories are boundaries:

```java
@ExtendWith(MockitoExtension.class)
class ProfileServiceImplTest {

  @Mock
  private ProfileRepository profileRepository;

  @Mock
  private CityRepository cityRepository;

  private ProfileService profileService;

  @BeforeEach
  void setUp() {
    CityService cityService = new CityServiceImpl(cityRepository);
    profileService = new ProfileServiceImpl(profileRepository, cityService);
  }
}
```

Mocking `CityService` here instead would tie the test to how `ProfileServiceImpl` splits its work, and the mock could drift from what `CityServiceImpl` really does while every test stays green.

## Designing for Mockability

At system boundaries, design interfaces that are easy to mock.

**1. Inject every boundary through the constructor**

Easy to mock, because the test passes a fixed `Clock`:

```java
OfferServiceImpl(OfferRepository offerRepository, Clock clock) {
  this.offerRepository = offerRepository;
  this.clock = clock;
}

Offer expire(Offer offer) {
  return offer.expiredAt(Instant.now(clock));
}
```

Hard to mock, because the time is read inside the method:

```java
Offer expire(Offer offer) {
  return offer.expiredAt(Instant.now());
}
```

**2. Give each call to another service its own client method**

Each method is mocked on its own and returns one shape:

```java
interface ListingClient {

  Optional<ListingSummary> findListing(UUID listingId);

  void markTraded(UUID listingId);
}
```

A generic client forces conditional logic into every mock and hides which endpoints a test exercises:

```java
interface ListingClient {

  <T> T call(HttpMethod method, String path, Object body, Class<T> type);
}
```
