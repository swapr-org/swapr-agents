# Good and Bad Tests

## Good Tests

**Through the seam**: call the seam's interface, let the service's own classes run for real, and check what comes back or what reaches a boundary.

```java
@Test
void updateSavesTrimmedNameCityAndRadius() {
  when(cityRepository.findById(ZURICH.id())).thenReturn(Optional.of(ZURICH));
  when(profileRepository.findById(USER_ID)).thenReturn(Optional.of(blank()));

  ProfileResponse updated = profileService.update(USER_ID, request("  Ben  ", ZURICH.id().toString(), "40"));

  assertThat(updated).isEqualTo(
      new ProfileResponse(USER_ID, "Ben", 40, new CityResponse(ZURICH.id(), "Zürich", "Zurich", "CH")));
  assertThat(saved()).extracting(Profile::displayName, Profile::city, Profile::radiusKm)
      .containsExactly("Ben", ZURICH, 40);
}
```

Characteristics:

- Tests behavior callers care about
- Uses the seam's public interface only
- Survives internal refactors
- Describes WHAT, not HOW
- One logical assertion per test

## Bad Tests

**Implementation-detail tests**: coupled to how the work is split between the service's own classes.

```java
@Test
void updateLooksUpTheCityBeforeSaving() {
  when(cityService.find(ZURICH.id())).thenReturn(Optional.of(ZURICH));

  profileService.update(USER_ID, request("Ben", ZURICH.id().toString(), "40"));

  InOrder order = inOrder(cityService, profileRepository);
  order.verify(cityService).find(ZURICH.id());
  order.verify(profileRepository).save(any());
}
```

Red flags:

- Mocking the service's own classes
- Testing private or package-private helpers directly
- Asserting on call counts or order
- Test breaks when refactoring without behavior change
- Test name describes HOW not WHAT
- Verifying through a side channel instead of the seam

**Side-channel tests**: reach past the seam to check a helper or internal state.

Bad, because it tests a helper whose behaviour belongs to the seam:

```java
@Test
void trimmedTextStripsWhitespace() {
  assertThat(TrimmedText.of("  Ben  ").value()).isEqualTo("Ben");
}
```

Good, because the same behaviour is checked through the seam:

```java
@Test
void updateSavesTheDisplayNameTrimmed() {
  when(cityRepository.findById(ZURICH.id())).thenReturn(Optional.of(ZURICH));
  when(profileRepository.findById(USER_ID)).thenReturn(Optional.of(blank()));

  profileService.update(USER_ID, request("  Ben  ", ZURICH.id().toString(), "40"));

  assertThat(saved().displayName()).isEqualTo("Ben");
}
```

**Tautological tests**: the expected value restates the implementation, so the test passes by construction.

Bad, because the expected value is the code's own constant:

```java
@Test
void newProfileGetsTheDefaultRadius() {
  when(profileRepository.findById(USER_ID)).thenReturn(Optional.of(blank()));

  ProfileResponse profile = profileService.getOrCreate(USER_ID);

  assertThat(profile.radiusKm()).isEqualTo(ProfileServiceImpl.DEFAULT_RADIUS_KM);
}
```

Good, because the expected value is an independent literal from the spec:

```java
@Test
void newProfileGetsTheDefaultRadius() {
  when(profileRepository.findById(USER_ID)).thenReturn(Optional.of(blank()));

  ProfileResponse profile = profileService.getOrCreate(USER_ID);

  assertThat(profile.radiusKm()).isEqualTo(25);
}
```
