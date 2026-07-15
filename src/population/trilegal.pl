:- module(trilegal_field, [
    trilegal_star/4,
    trilegal_star_count/2,
    trilegal_population_metadata/2
]).

:- use_module(library(crypto)).
:- use_module(library(readutil)).
:- use_module(prng).

:- dynamic cached_trilegal/2.

:- prolog_load_context(directory, Here),
   absolute_file_name('../../corpus/trilegal/kepler_10_b_trilegal_1.7.dat', File,
                      [relative_to(Here)]),
   asserta(trilegal_file(kepler_10_b, File)).

/** <module> Adapter for a pinned target-direction TRILEGAL 1.7 run */

trilegal_population_metadata(Target,
        trilegal(version('1.7'), coordinates_icrs(285.6792980, 50.2414842),
                  area_square_degrees(0.1), limiting_kepler_mag(21.0),
                  binaries(disabled_for_external_binary_prior),
                  file(Relative), sha256(Hash))) :-
    trilegal_file(Target, File),
    relative_data_file(File, Relative),
    crypto_file_hash(File, Hash, [algorithm(sha256), encoding(octet)]).

trilegal_star_count(Target, Count) :-
    trilegal_rows(Target, Rows),
    length(Rows, Count).

trilegal_star(Target, State0,
        field_star(component(Component), age_log_years(LogAge),
                   metallicity_dex(Metallicity), distance_modulus(Mu0),
                   extinction_av(Av), mass_solar(Mass), radius_solar(Radius),
                   teff_kelvin(Teff), log_g(LogG), kepler_mag(Kp)), State) :-
    trilegal_rows(Target, Rows),
    choose(Rows, State0,
           row(Component, LogAge, Metallicity, Mu0, Av, Mass,
               Radius, Teff, LogG, Kp), State).

trilegal_rows(Target, Rows) :-
    cached_trilegal(Target, Rows),
    !.
trilegal_rows(Target, Rows) :-
    trilegal_file(Target, File),
    setup_call_cleanup(
        open(File, read, Stream),
        read_trilegal_rows(Stream, Rows),
        close(Stream)),
    Rows \= [],
    asserta(cached_trilegal(Target, Rows)).

read_trilegal_rows(Stream, Rows) :-
    read_line_to_string(Stream, Line),
    (   Line == end_of_file
    ->  Rows = []
    ;   ( trilegal_row(Line, Row) -> Rows = [Row|Rest] ; Rows = Rest ),
        read_trilegal_rows(Stream, Rest)
    ).

trilegal_row(Line,
        row(Component, LogAge, Metallicity, Mu0, Av, Mass,
            Radius, Teff, LogG, Kp)) :-
    normalize_space(string(Trimmed), Line),
    Trimmed \= "",
    \+ sub_string(Trimmed, 0, 1, _, "#"),
    split_string(Trimmed, " \t", " \t", Fields),
    maplist(number_string, Numbers, Fields),
    nth1(1, Numbers, Component),
    nth1(2, Numbers, LogAge),
    nth1(3, Numbers, Metallicity),
    nth1(5, Numbers, Mu0),
    nth1(6, Numbers, Av),
    nth1(8, Numbers, Mass),
    nth1(10, Numbers, LogTeff),
    nth1(11, Numbers, LogG),
    nth1(30, Numbers, Kp),
    Radius is sqrt(Mass * 10.0 ** (4.438 - LogG)),
    Teff is 10.0 ** LogTeff.

relative_data_file(File, Relative) :-
    sub_atom(File, Before, _, _, '/corpus/'),
    !,
    Start is Before + 1,
    sub_atom(File, Start, _, 0, Relative).
relative_data_file(File, File).

