// G9b normalized finite reference. No RNG and no sampling entry point is used.
functions {
  matrix severity_states(vector q, int P, int R, int T, int K,
                         int noncentered, int is_static) {
    int nt = is_static ? 1 : T;
    int c = P+R*nt+R*(K-2);
    matrix[R,T] s;
    for (r in 1:R) s[r,1]=q[P+r];
    for (t in 2:T) for (r in 1:R) {
      if (is_static) s[r,t]=s[r,1];
      else if (noncentered) s[r,t]=s[r,t-1]+exp(q[c+r])*q[P+(t-1)*R+r];
      else s[r,t]=q[P+(t-1)*R+r];
    }
    return s;
  }
  matrix full_steps(vector q, int P, int R, int T, int K, int is_static) {
    int b = P+R*(is_static ? 1 : T);
    matrix[R,K-1] v = rep_matrix(0,R,K-1);
    if (K>2) for (r in 1:R) for (k in 1:K-2) {
      v[r,k]=q[b+(k-1)*R+r];
      v[r,K-1]-=v[r,k];
    }
    return v;
  }
  real full_prior(vector q, matrix s, matrix v, int P, int R, int T, int K,
                  real mu_sigma, int noncentered, int is_static) {
    int nt = is_static ? 1 : T;
    int c = P+R*nt+R*(K-2);
    real lp = std_normal_lpdf(head(q,P));
    if (!is_static) for (r in 1:R) {
      real sigma=exp(q[c+r]);
      if (is_inf(sigma) || sigma==0) reject("innovation SD overflow/underflow");
    }
    // Source product of L normal kernels, corrected to a density in K-2 free steps.
    for (r in 1:R) lp+=std_normal_lpdf(v[r])+0.5*log(2*pi()*(K-1));
    if (is_static || noncentered)
      lp+=std_normal_lpdf(segment(q,P+1,R*nt));
    else {
      lp+=std_normal_lpdf(s[,1]);
      for (r in 1:R) {
        real sigma=exp(q[c+r]);
        for (t in 2:T) lp+=normal_lpdf(s[r,t] | s[r,t-1],sigma);
      }
    }
    if (!is_static) lp+=normal_lpdf(tail(q,R) | mu_sigma,1);
    return lp;
  }
}
data {
  int<lower=1> P;
  int<lower=1> R;
  int<lower=2> T;
  int<lower=2> K;
  int<lower=1> N;
  array[N] int<lower=1,upper=P> person;
  array[N] int<lower=1,upper=R> rater;
  array[N] int<lower=1,upper=T> time;
  array[N] int<lower=0,upper=K-1> score;
  real mu_sigma;
  int<lower=0,upper=1> noncentered;
  int<lower=0,upper=1> is_static;
}
transformed data {
  int nt = is_static ? 1 : T;
  int dim = P+R*nt+R*(K-2)+(1-is_static)*R;
  if (is_inf(mu_sigma) || is_nan(mu_sigma)) reject("finite prior mean required");
  if (is_static && noncentered) reject("static target is centered");
}
parameters { vector[dim] q; }
transformed parameters {
  matrix[R,T] severity=severity_states(q,P,R,T,K,noncentered,is_static);
  matrix[R,K-1] steps=full_steps(q,P,R,T,K,is_static);
  matrix[N,K] category_logprob;
  vector[N] row_loglikelihood;
  real prior=full_prior(q,severity,steps,P,R,T,K,mu_sigma,noncentered,is_static);
  for (n in 1:N) {
    vector[K] logits;
    real cumulative_step=0;
    logits[1]=0;
    for (k in 2:K) {
      cumulative_step+=steps[rater[n],k-1];
      logits[k]=1.7*((k-1)*(q[person[n]]-severity[rater[n],time[n]])-cumulative_step);
    }
    category_logprob[n]=log_softmax(logits)';
    row_loglikelihood[n]=category_logprob[n,score[n]+1];
  }
}
model { target+=prior+sum(row_loglikelihood); }
generated quantities {
  // Deterministic echoes enable checking parameter identities and constants.
  real full_density=prior+sum(row_loglikelihood);
  real log_prior=prior;
  matrix[N,K] full_logprobs=category_logprob;
  matrix[R,T] severity_out=severity;
  matrix[R,K-1] steps_out=steps;
}
