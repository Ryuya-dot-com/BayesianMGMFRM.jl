function concurrent_ratings_fixture()
    rows=NamedTuple[]
    for g in 1:3,r0 in 1:2
        r=2(g-1)+r0;study=g==3 ? "english_20" : "main_222"
        cells=g==3 ? (1:1) : (1:5)
        tokens=[(c,s,w) for c in cells for s in 1:2 for w in 1:5]
        count=g==3 ? 150 : 100;n=0;epoch=0
        while n<count
            epoch+=1
            for index in sortperm(1:length(tokens);by=i->mod((i+7r+13epoch)^3,101))
                n+=1;n>count && break
                c,s,w=tokens[index];l1=c==1 ? "ENG" : c<=3 ? "JPN" : "CHN"
                style=c in (3,5) ? "accented" : "natural";ss="$l1-$style-$s"
                push!(rows,(;source=BayesianMGMFRM.Models.ThreeIndicator.Concurrent.SOURCES[g],experiment=study,trial_index=n,
                    block_index=div(n-1,25)+1,within_block_index=mod(n-1,25)+1,
                    speaker_id="$l1-$s",speaker_l1=l1,style,word_number=string(w),target_word="word$w",
                    rater_id="r$r",token_id="$ss-w$w",speaker_style_id=ss,
                    accentedness=mod(n+r+s,9)+1,comprehensibility=mod(2n+w,9)+1,intelligibility_exact=mod(n+r+w,2)))
            end
        end
    end
    rows
end
