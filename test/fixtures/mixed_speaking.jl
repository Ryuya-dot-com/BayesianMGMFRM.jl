function mixed_speaking_fixture()
    # 6 speakers x 2 clips = 12 performances, 4 listeners -> 24 events
    speakers = String[]; clips = String[]; listeners = String[]
    rate = Float64[]; accent = Float64[]; comp = Int[]
    intel = Vector{Union{Missing,Int}}(); trials = Int[]; cond = String[]
    rng = MersenneTwister(20261117)
    all_listeners = ["L1", "L2", "L3", "L4"]
    for s_i in 1:6, c_i in 1:2
        spk = "S$s_i"; clp = "S$(s_i)_C$(c_i)"
        r_val = round(3.0 + 0.35 * (s_i - 3.5) + (c_i == 1 ? -0.3 : 0.3); digits = 3)
        # Assign 2 distinct listeners per clip so every speaker, clip, and listener is well connected
        pair = [all_listeners[mod1(s_i + c_i - 1, 4)], all_listeners[mod1(s_i + c_i + 1, 4)]]
        for (li_pos, lst) in enumerate(pair)
            push!(speakers, spk); push!(clips, clp); push!(listeners, lst)
            push!(rate, r_val)
            # Include exact 0.0 and 100.0 endpoints on ZOIB alongside interior values
            ev_id = length(speakers)
            acc_v = ev_id == 1 ? 0.0 : ev_id == 6 ? 100.0 : clamp(round(52.0 + 9.0 * (s_i - 3.5) - 4.0 * li_pos + 6.0 * randn(rng); digits = 1), 5.0, 95.0)
            push!(accent, acc_v)
            push!(comp, clamp(round(Int, 3.0 + 0.55 * (s_i - 3.5) - 0.3 * li_pos + 0.6 * randn(rng)), 1, 5))
            nt = isodd(ev_id) ? 10 : 12
            push!(trials, nt)
            # Partial-outcome mask (C5): every 4th event omits transcription (`without` condition)
            if mod(ev_id, 4) == 0
                push!(cond, "without")
                push!(intel, missing)
            else
                push!(cond, "with")
                p_c = 1.0 / (1.0 + exp(-(0.7 + 0.45 * (s_i - 3.5) - 0.25 * li_pos)))
                push!(intel, rand(rng, Binomial(nt, p_c)))
            end
        end
    end
    return (; speaker = speakers, clip = clips, listener = listeners, rate,
              accent, comp, intel, words_total = trials, condition = cond)
end
